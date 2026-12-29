# frozen_string_literal: true

require "net/http"
require "base64"
require "digest"
require "fileutils"
require "json"
require "open3"
require "tmpdir"

module Jekyll::Spaceship
  class MermaidProcessor < Processor
    exclude :none

    # Modes that render diagrams locally with Mermaid CLI (mmdc)
    LOCAL_MODES = ['pre-build', 'pre-build-inline'].freeze
    PRE_FETCH_MODES = (LOCAL_MODES + ['pre-fetch']).freeze

    # SVG files of 'pre-build' diagrams, by path relative to the site
    # destination; written once the site is written
    @@svg_files = {}

    def self.svg_files
      @@svg_files
    end

    def self.write_svg_files(site)
      @@svg_files.each do |path, svg|
        dest = File.join(site.dest, path)
        next if File.exist?(dest) && File.read(dest) == svg

        FileUtils.mkdir_p(File.dirname(dest))
        File.write(dest, svg)
      end
    end

    Jekyll::Hooks.register(:site, :after_reset) { MermaidProcessor.svg_files.clear }
    Jekyll::Hooks.register(:site, :post_write) { |site| MermaidProcessor.write_svg_files(site) }

    def self.config
      {
        'mode' => 'default',
        'syntax' => {
          'code' => 'mermaid!',
          'custom' => ['@startmermaid', '@endmermaid']
        },
        'css' => {
          'class' => 'mermaid'
        },
        'config' => {
          'theme' => 'default'
        },
        'mmdc_args' => [],
        'svg_dir' => 'assets/mermaid',
        'src' => 'https://mermaid.ink/svg/'
      }
    end

    def markdown_may_apply?(content)
      syntax = self.config['syntax']
      markers = [syntax['code'], *syntax['custom'][-2, 2]].map(&:to_s)
      # markers are used inside regexps: one with regexp syntax can't be
      # looked for as plain text
      return true unless markers.all? { |m| Regexp.escape(m) == m }

      markers.any? { |m| content.include?(m) }
    end

    def on_handle_markdown(content)
      # match custom mermaid block and code block
      syntax = self.config['syntax']
      code_name = syntax['code']
      custom = syntax['custom'][-2, 2]

      patterns = [
        /((`{3,})\s*#{code_name}((?:.|\n)*?)\2)/,
        /((?<!\\)(#{custom[0]})((?:.|\n)*?)(?<!\\)(#{custom[1]}))/
      ]

      patterns.each do |pattern|
        content = handle_mermaid_block(pattern, content)
      end

      # handle escape custom mermaid block
      content.gsub(/\\(#{custom[0]}|#{custom[1]})/, '\1')
    end

    def handle_mermaid_block(pattern, content)
      content.scan pattern do |match|
        match = match.select { |m| not m.nil? }
        block = match[0]
        code = match[2]

        self.handled = true

        # block form: the rendered svg can hold backslashes
        html = handle_mermaid(code)
        content = content.gsub(block) { html }
      end
      content
    end

    def handle_mermaid(code)
      # Handle extra empty lines, otherwise it would cause error
      code = code.gsub(/\n\s*\n/, "\n%%-\n")

      # encode to UTF-8
      code = code.encode('UTF-8')

      # render mode
      mode = self.config['mode']
      data = render_locally(code, mode) if LOCAL_MODES.include?(mode)
      data ||= fallback_mermaid_data(code, mode)

      # return img tag
      data['class'] = self.config['css']['class']
      self.class.make_img_tag(data)
    end

    # A cached page skips the markdown stage: register its svg files again
    def restore_from_cache(page, handled)
      super
      return unless self.config['mode'] == 'pre-build'

      MermaidProcessor.svg_files.merge!(page_state['svg_files'] || {})
    end

    def fallback_mermaid_data(code, mode)
      url = get_url(code)
      fallback = { 'type' => 'url', 'body' => url }
      return fallback unless PRE_FETCH_MODES.include?(mode)

      data = self.class.fetch_img_data(url)
      data || fallback
    end

    # Image data for a diagram rendered with mmdc, or nil to fall back
    def render_locally(code, mode)
      code = code.strip
      digest = Digest::SHA256.hexdigest(
        [code, config['config'].to_json, mmdc_args].to_json
      )
      svg = Cache.fetch("mmdc:#{digest}") { render_svg(code, digest) }
      if svg.nil?
        logger.warn "#{mode} failed; falling back to pre-fetch"
        return
      end
      return { 'type' => 'image/svg+xml', 'body' => svg } if mode == 'pre-build-inline'

      path = File.join(config['svg_dir'], "#{digest[0, 16]}.svg")
      MermaidProcessor.svg_files[path] = svg
      (page_state['svg_files'] ||= {})[path] = svg
      { 'type' => 'url', 'body' => "#{page.site.baseurl}/#{path}" }
    end

    def render_svg(code, digest)
      mmdc = mmdc_command
      if mmdc.nil?
        logger.warn 'mmdc not found in node_modules/.bin or PATH'
        return
      end

      Dir.mktmpdir('jekyll-spaceship-mermaid') do |dir|
        config_file = File.join(dir, 'config.json')
        output = File.join(dir, 'diagram.svg')
        File.write(config_file, (config['config'] || {}).to_json)
        # a unique svg id: mermaid scopes the diagram's css by it, so
        # diagrams sharing a page would otherwise restyle each other
        _, stderr, status = Open3.capture3(
          mmdc, '-q', '-i', '-', '-o', output, '-c', config_file,
          '-I', "mermaid-#{digest[0, 16]}", *mmdc_args,
          stdin_data: code
        )
        unless status.success? && File.file?(output)
          logger.warn "mmdc failed: #{stderr.to_s.strip.lines.first}"
          return
        end
        File.read(output)
      end
    rescue SystemCallError => e
      logger.warn "mmdc failed: #{e.message}"
      nil
    end

    def mmdc_args
      Array(config['mmdc_args']).map(&:to_s)
    end

    # The site's own Mermaid CLI (node_modules/.bin), else one on PATH
    def mmdc_command
      name = Gem.win_platform? ? 'mmdc.cmd' : 'mmdc'
      dirs = [File.join(page.site.source, 'node_modules', '.bin')]
      dirs += ENV.fetch('PATH', '').split(File::PATH_SEPARATOR)
      dirs.map { |dir| File.join(dir, name) }
        .find { |bin| File.file?(bin) && File.executable?(bin) }
    end

    def get_url(code)
      src = self.config['src']

      # wrap code
      code = {
        'code' => code.gsub(/^\s*|\s*$/, ''),
        'mermaid' => config['config']
      }.to_json

      # set default method
      src += '{code}' if src.match(/\{.*\}/).nil?

      # encode to base64 string
      if src.include?('{code}')
        code = Base64.urlsafe_encode64(code, padding: false)
        return src.gsub('{code}', code)
      else
        raise "No supported src ! #{src}"
      end
    end
  end
end
