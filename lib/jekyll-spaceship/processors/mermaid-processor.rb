# frozen_string_literal: true

require "net/http"
require "base64"
require "digest"
require "json"
require "open3"
require "tmpdir"
require "zlib"

module Jekyll::Spaceship
  class MermaidProcessor < Processor
    # renders 'pre-build' and 'pre-build-inline' diagrams with Mermaid CLI
    include LocalDiagram
    # diagrams in fenced blocks and between the custom markers
    include DiagramScanner

    exclude :none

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
        # seconds mmdc may run for a diagram before it is stopped
        'mmdc_timeout' => 60,
        'svg_dir' => 'assets/mermaid',
        # with false, a diagram the local modes can't render is never sent
        # to mermaid.ink: its source is shown instead
        'server_fallback' => true,
        # seconds to connect to the server and to wait for its answer
        'timeout' => { 'open' => 5, 'read' => 15 },
        # {pako}: the diagram deflated, {code}: in base64 (appended when
        # src has no placeholder)
        'src' => 'https://mermaid.ink/svg/pako:{pako}'
      }
    end

    PLACEHOLDERS = ['{code}', '{pako}'].freeze

    # Raised for a src whose placeholders can't be filled
    class UnsupportedSrc < StandardError; end

    # Feed readers drop inline svg: a link to the entry instead
    def on_handle_feed(body, url)
      Feed::Fallback.diagrams(body, url, config['css']['class'])
    end

    def render_diagram(code, standalone:)
      handle_mermaid(code, standalone: standalone)
    end

    # An img tag or svg for the diagram; when no mode can render it, its
    # source as a code block
    def handle_mermaid(code, standalone: true)
      # before blank lines become comments at the start of a line
      source = dedent(code).encode('UTF-8')

      # Handle extra empty lines, otherwise it would cause error
      code = source.gsub(/\n\s*\n/, "\n%%-\n")

      data = render_data(code)
      return source_block(source, standalone, 'mermaid') if data.nil?

      # return img tag; the fetched data is cached: change a copy
      data = data.merge(
        'class' => self.config['css']['class'],
        'alt' => diagram_title(source),
        # Mermaid's labels are html in the svg
        'foreign_object' => true
      )
      self.class.make_img_tag(data)
    end

    # Image data for the diagram in the configured mode, else nil
    def render_data(code)
      mode = self.config['mode']
      if LOCAL_MODES.include?(mode)
        data = render_locally(code, mode)
        return data unless data.nil?

        if self.config['server_fallback'] == false
          logger.warn "#{describe_page}#{mode} failed; server_fallback is false, so the " \
                      'diagram is not sent to mermaid.ink: showing its source'
          return
        end
        logger.warn "#{describe_page}#{mode} failed; falling back to pre-fetch"
      end
      fallback_mermaid_data(code, mode)
    rescue UnsupportedSrc => e
      logger.warn "#{describe_page}#{e.message}: showing the diagram's source"
      nil
    end

    # The diagram's text alternative: its accTitle, else the title of its
    # front matter, else a generic one
    def diagram_title(code)
      title = code[/^[ \t]*accTitle[ \t]*:[ \t]*(\S.*?)[ \t]*$/, 1]
      front = code[/\A---[ \t]*\n(.*?)\n---[ \t]*(?:\n|\z)/m, 1]
      title ||= front[/^title[ \t]*:[ \t]*(["']?)(\S.*?)\1[ \t]*$/, 2] if front
      title.nil? || title.empty? ? 'Mermaid diagram' : title
    end

    def fallback_mermaid_data(code, mode)
      url = get_url(code)
      warn_long_url(url)
      fallback = { 'type' => 'url', 'body' => url }
      return fallback unless PRE_FETCH_MODES.include?(mode)

      data = self.class.fetch_img_data(url, config['timeout'])
      return unique_ids(data, code) unless data.nil?

      status = self.class.refused_status(url)
      if status
        # an invalid diagram: its link would be a broken image
        logger.warn "#{describe_page}mermaid.ink refused a diagram (#{status}): showing its source"
        return
      end
      logger.warn "#{describe_page}a diagram couldn't be fetched from mermaid.ink: linking it"
      fallback
    end

    # Mermaid gives every svg it renders the same id, which scopes its
    # styles and names its markers: two on a page would restyle each other.
    # The svg's id and every reference to it become the diagram's own, as
    # mmdc makes them in the local modes.
    def unique_ids(data, code)
      return data unless data['type'].to_s.include?('svg')

      id = data['body'][/<svg\b[^>]*?\sid="([^"]+)"/, 1]
      return data if id.nil?

      unique = "mermaid-#{diagram_digest(code)[0, 16]}"
      data.merge('body' => data['body'].gsub(/(?<![A-Za-z0-9])#{Regexp.escape(id)}(?![A-Za-z0-9])/, unique))
    end

    # Servers and browsers refuse URLs much longer than this
    MAX_URL = 8000

    @@long_urls = {}

    def self.reset_long_urls
      @@long_urls = {}
    end

    def warn_long_url(url)
      return if url.length <= MAX_URL || @@long_urls.key?(url)

      @@long_urls[url] = true
      logger.warn "#{describe_page}a diagram makes a URL of #{url.length} characters, which " \
                  'servers may refuse: render it locally with the pre-build or pre-build-inline mode'
    end

    def describe_page
      path = page.respond_to?(:relative_path) ? page.relative_path : nil
      path ? "#{path}: " : ''
    end

    def diagram_digest(code)
      Digest::SHA256.hexdigest([code, config['config'].to_json, mmdc_args].to_json)
    end

    # Image data for a diagram rendered with mmdc, or nil to fall back
    def render_locally(code, mode)
      digest = diagram_digest(code)
      svg = Cache.fetch("mmdc:#{digest}") { render_svg(code, digest) }
      return if svg.nil?

      svg_data(svg, digest, mode)
    end

    def render_svg(code, digest)
      mmdc = mmdc_command
      if mmdc.nil?
        logger.warn "#{describe_page}mmdc not found in node_modules/.bin or PATH"
        return
      end

      Dir.mktmpdir('jekyll-spaceship-mermaid') do |dir|
        config_file = File.join(dir, 'config.json')
        output = File.join(dir, 'diagram.svg')
        File.write(config_file, (config['config'] || {}).to_json)
        # a unique svg id: mermaid scopes the diagram's css by it, so
        # diagrams sharing a page would otherwise restyle each other
        _, stderr, status = LocalDiagram.capture(
          mmdc, '-q', '-i', '-', '-o', output, '-c', config_file,
          '-I', "mermaid-#{digest[0, 16]}", *mmdc_args,
          stdin_data: code, timeout: mmdc_timeout
        )
        unless status.success? && File.file?(output)
          logger.warn "#{describe_page}mmdc failed: #{stderr.to_s.strip.lines.first}"
          return
        end
        File.read(output)
      end
    rescue LocalDiagram::CommandTimeout => e
      logger.warn "#{describe_page}mmdc #{e.message}: stopped it"
      nil
    rescue SystemCallError => e
      logger.warn "#{describe_page}mmdc failed: #{e.message}"
      nil
    end

    def mmdc_args
      Array(config['mmdc_args']).map(&:to_s)
    end

    def mmdc_timeout
      value = config['mmdc_timeout']
      value.is_a?(Numeric) && value.positive? ? value : 60
    end

    # The site's own Mermaid CLI (node_modules/.bin), else one on PATH
    def mmdc_command
      name = Gem.win_platform? ? 'mmdc.cmd' : 'mmdc'
      find_command([name], [File.join(page.site.source, 'node_modules', '.bin')])
    end

    # The diagram without surrounding blank lines and the indentation all
    # its lines share (e.g. a block in a list item), keeping the rest:
    # mindmaps and other diagrams are structured by indentation
    def dedent(code)
      code = code.sub(/\A(?:[ \t]*\n)+/, '').rstrip
      indent = code.scan(/^[ \t]*(?=\S)/).map(&:size).min || 0
      code.gsub(/^[ \t]{0,#{indent}}/, '')
    end

    # The diagram's URL: src with the diagram and the mermaid config, as
    # JSON, deflated (zlib, as mermaid.ink's pako:) at {pako} or in base64
    # at {code} (appended when src has no placeholder)
    def get_url(code)
      src = self.config['src']

      # set default method
      src += '{code}' if src.match(/\{.*\}/).nil?

      unsupported = src.scan(/\{[^{}]*\}/) - PLACEHOLDERS
      raise UnsupportedSrc, "No supported src ! unsupported placeholder #{unsupported.join(', ')} in #{src}" unless unsupported.empty?

      json = { 'code' => dedent(code), 'mermaid' => config['config'] }.to_json
      src.gsub('{code}') { Base64.urlsafe_encode64(json, padding: false) }
        .gsub('{pako}') { Base64.urlsafe_encode64(Zlib::Deflate.deflate(json, Zlib::BEST_COMPRESSION), padding: false) }
    end
  end

  Jekyll::Hooks.register(:site, :after_reset) { MermaidProcessor.reset_long_urls }
end
