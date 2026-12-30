# frozen_string_literal: true

require "net/http"
require "base64"
require "digest"
require "json"
require "open3"

module Jekyll::Spaceship
  class PlantumlProcessor < Processor
    # renders 'pre-build' and 'pre-build-inline' diagrams with PlantUML
    include LocalDiagram

    exclude :none

    def self.config
      {
        'mode' => 'default',
        'syntax' => {
          'code' => 'plantuml!',
          'custom' => ['@startuml', '@enduml']
        },
        'css' => {
          'class' => 'plantuml'
        },
        # local rendering: a plantuml jar (relative to the site source)
        # run with java, else a plantuml command on PATH
        'jar' => nil,
        'java' => 'java',
        'plantuml_args' => [],
        'svg_dir' => 'assets/plantuml',
        'src' => 'https://www.plantuml.com/plantuml/svg/'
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
      # match custom plantuml block and code block
      syntax = self.config['syntax']
      code_name = syntax['code']
      custom = syntax['custom'][-2, 2]

      patterns = [
        # the fence name ends there: `plantuml` doesn't take `plantuml!`
        /((`{3,})\s*#{code_name}(?=\s)((?:.|\n)*?)\2)/,
        /((?<!\\)(#{custom[0]})((?:.|\n)*?)(?<!\\)(#{custom[1]}))/
      ]

      patterns.each do |pattern|
        content = handle_plantuml_block(pattern, content)
      end

      # handle escape custom plantuml block
      content.gsub(/\\(#{custom[0]}|#{custom[1]})/, '\1')
    end

    # Feed readers drop inline svg: a link to the entry instead
    def on_handle_feed(body, url)
      Feed::Fallback.diagrams(body, url, config['css']['class'])
    end

    def handle_plantuml_block(pattern, content)
      content.scan pattern do |match|
        match = match.select { |m| not m.nil? }
        block = match[0]
        code = match[2]

        self.handled = true

        # block form: the rendered svg can hold backslashes
        html = handle_plantuml(code)
        content = content.gsub(block) { html }
      end
      content
    end

    def handle_plantuml(code)
      # wrap plantuml code
      code = "@startuml#{code}@enduml".encode('UTF-8')

      # render mode
      mode = self.config['mode']
      data = render_locally(code, mode) if LOCAL_MODES.include?(mode)
      data ||= fallback_plantuml_data(code, mode)

      # return img tag
      data['class'] = self.config['css']['class']
      self.class.make_img_tag(data)
    end

    def fallback_plantuml_data(code, mode)
      url = self.get_url(code)
      fallback = { 'type' => 'url', 'body' => url }
      return fallback unless PRE_FETCH_MODES.include?(mode)

      self.class.fetch_img_data(url) || fallback
    end

    # Image data for a diagram rendered with plantuml, or nil to fall back
    def render_locally(code, mode)
      digest = Digest::SHA256.hexdigest([code, plantuml_args].to_json)
      svg = Cache.fetch("plantuml:#{digest}") { render_svg(code) }
      if svg.nil?
        logger.warn "#{mode} failed; falling back to pre-fetch"
        return
      end
      svg_data(svg, digest, mode)
    end

    def render_svg(code)
      command = plantuml_command
      return if command.nil?

      svg, stderr, status = Open3.capture3(
        *command, '-tsvg', '-pipe', '-charset', 'UTF-8', *plantuml_args,
        stdin_data: code
      )
      message = stderr.to_s.strip.lines.first(3).map(&:strip).join(' ')
      return svg if status.success? && svg.include?('<svg')

      # a diagram with errors: plantuml exits with 200 and draws the error,
      # as the server would
      if status.exitstatus == 200 && svg.include?('<svg')
        logger.warn "plantuml found errors in a diagram, showing them: #{message}"
        return svg
      end

      logger.warn "plantuml failed: #{message}"
      nil
    rescue SystemCallError => e
      logger.warn "plantuml failed: #{e.message}"
      nil
    end

    def plantuml_args
      Array(config['plantuml_args']).map(&:to_s)
    end

    # The configured jar run with java, else a plantuml command on PATH
    def plantuml_command
      jar = config['jar'].to_s
      unless jar.empty?
        path = File.expand_path(jar, page.site.source)
        unless File.file?(path)
          logger.warn "plantuml jar not found: #{path}"
          return
        end
        # headless: no window or dock icon for the java process
        return [config['java'].to_s, '-Djava.awt.headless=true', '-jar', path]
      end

      names = Gem.win_platform? ? ['plantuml.bat', 'plantuml.cmd', 'plantuml.exe'] : ['plantuml']
      bin = find_command(names)
      logger.warn 'plantuml not found: set plantuml-processor.jar or put plantuml on PATH' if bin.nil?
      bin && [bin]
    end

    def get_url(code)
      src = self.config['src']

      # set default method
      src += '{hexcode}' if src.match(/\{.*\}/).nil?

      # encode to hex string
      if src.include?('{hexcode}')
        code = '~h' + code.unpack("H*").first
        return src.gsub('{hexcode}', code)
      else
        raise "No supported src ! #{src}"
      end
    end
  end
end
