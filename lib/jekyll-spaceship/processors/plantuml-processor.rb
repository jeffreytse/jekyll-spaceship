# frozen_string_literal: true

require "net/http"
require "base64"
require "digest"
require "json"
require "open3"
require "zlib"

module Jekyll::Spaceship
  class PlantumlProcessor < Processor
    # renders 'pre-build' and 'pre-build-inline' diagrams with PlantUML
    include LocalDiagram
    # diagrams in fenced blocks and between the custom markers
    include DiagramScanner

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
        # with false, a diagram pre-build can't render is never sent to
        # the server: its source is shown instead
        'server_fallback' => true,
        # seconds to connect to the server and to wait for its answer
        'timeout' => { 'open' => 5, 'read' => 15 },
        'src' => 'https://www.plantuml.com/plantuml/svg/'
      }
    end

    # Feed readers drop inline svg: a link to the entry instead
    def on_handle_feed(body, url)
      Feed::Fallback.diagrams(body, url, config['css']['class'])
    end

    def render_diagram(code, standalone:)
      handle_plantuml(code, standalone: standalone)
    end

    # An img tag or svg for the diagram; with server_fallback: false and
    # no local rendering, its source as a code block
    def handle_plantuml(code, standalone: true)
      # wrap plantuml code
      code = "@startuml#{code}@enduml".encode('UTF-8')

      # render mode
      mode = self.config['mode']
      if LOCAL_MODES.include?(mode)
        data = render_locally(code, mode)
        if data.nil? && self.config['server_fallback'] == false
          logger.warn "#{mode} failed; server_fallback is false, so the diagram " \
                      'is not sent to the server: showing its source'
          return source_block(code, standalone, 'plantuml')
        end
        logger.warn "#{mode} failed; falling back to pre-fetch" if data.nil?
      end
      data ||= fallback_plantuml_data(code, mode)

      # return img tag; the fetched data is cached: change a copy
      data = data.merge('class' => self.config['css']['class'], 'alt' => diagram_title(code))
      self.class.make_img_tag(data)
    end

    # The diagram's title, else a generic text alternative
    def diagram_title(code)
      title = code[/^[ \t]*title[ \t]+(\S.*?)[ \t]*$/i, 1]
      title ||= code[/^[ \t]*title[ \t]*\n(.*?)\n[ \t]*end[ \t]*title/im, 1]&.split("\n")&.map(&:strip)&.join(' ')
      title.nil? || title.empty? ? 'PlantUML diagram' : title
    end

    def fallback_plantuml_data(code, mode)
      url = self.get_url(code)
      warn_long_url(url)
      fallback = { 'type' => 'url', 'body' => url }
      return fallback unless PRE_FETCH_MODES.include?(mode)

      self.class.fetch_img_data(url, self.config['timeout']) || fallback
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
      logger.warn "a diagram makes a URL of #{url.length} characters, which servers " \
                  'may refuse: render it locally with the pre-build or pre-build-inline mode'
    end

    # Image data for a diagram rendered with plantuml, or nil to fall back
    def render_locally(code, mode)
      digest = Digest::SHA256.hexdigest([code, plantuml_args].to_json)
      svg = Cache.fetch("plantuml:#{digest}") { render_svg(code) }
      return if svg.nil?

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

    # The diagram's URL: src with the diagram in PlantUML's encoding at
    # {encoded} (the default, appended), or hex encoded at {hexcode}
    def get_url(code)
      src = self.config['src']

      # set default method
      src += '{encoded}' if src.match(/\{.*\}/).nil?

      unless src.include?('{encoded}') || src.include?('{hexcode}')
        raise "No supported src ! #{src}"
      end

      src.gsub('{encoded}') { self.class.encode(code) }
        .gsub('{hexcode}') { "~h#{code.unpack1('H*')}" }
    end

    PLANTUML_ALPHABET = '0-9A-Za-z\-_'

    # PlantUML's encoding: the UTF-8 text deflated (raw, at best
    # compression), then in base64 with PlantUML's alphabet, 0-9A-Za-z-_
    # for 0..63, and a short last group padded with zero bits (its
    # encode6bit and append3bytes)
    def self.encode(code)
      deflate = Zlib::Deflate.new(Zlib::BEST_COMPRESSION, -Zlib::MAX_WBITS)
      data = deflate.deflate(code.encode('UTF-8'), Zlib::FINISH)
      deflate.close
      Base64.strict_encode64(data).tr('A-Za-z0-9+/=', "#{PLANTUML_ALPHABET}0")
    end
  end

  Jekyll::Hooks.register(:site, :after_reset) { PlantumlProcessor.reset_long_urls }
end
