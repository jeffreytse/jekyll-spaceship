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

    def markdown_may_apply?(content)
      syntax = self.config['syntax']
      markers = [syntax['code'], *syntax['custom'][-2, 2]].map(&:to_s)
      # markers are used inside regexps: one with regexp syntax can't be
      # looked for as plain text
      return true unless markers.all? { |m| Regexp.escape(m) == m }

      markers.any? { |m| content.include?(m) }
    end

    # blockquote markers, indentation, the fence and its info string
    FENCE = /\A(?<quote>(?:[ ]{0,3}>[ ]?)*)(?<indent>[ \t]*)(?<fence>`{3,}|~{3,})(?<info>.*)\z/.freeze
    QUOTE = /\A(?:[ ]{0,3}>[ ]?)*/.freeze
    # the text before a marker when it is only a container's: blockquote
    # markers and indentation
    CONTAINER = /\A(?:[ ]{0,3}>[ ]?)*[ \t]*\z/.freeze
    LIST_ITEM = /\A([ \t]*)([*+-]|\d{1,9}[.)])([ \t]+)\S/.freeze
    # a code span: a backtick run up to the next run as long, within a
    # paragraph
    CODE_SPAN = /(?<![`\\])(`+)(?!`)(?:(?!\n(?:[ ]{0,3}>[ ]?)*[ \t]*\n)[\s\S])*?(?<!`)\1(?!`)/.freeze
    MASK = /\u0000(\d+)\u0000/.freeze

    # Diagrams in fenced blocks and between the custom markers. Code is
    # never a diagram: code spans, other fenced blocks and indented code
    # are left as they are, markers and all.
    def on_handle_markdown(content)
      out = +''
      text = +''
      lines = content.lines
      lists = []
      blank = true
      in_custom = false
      @in_indented_code = false
      index = 0
      while index < lines.size
        line = lines[index]
        raw = line.chomp
        quote = raw[QUOTE]
        rest = raw[quote.size..]

        if in_custom
          text << line
          in_custom = custom_open?(raw, true)
          blank = false
          index += 1
          next
        end

        if indented_code?(rest, lists, blank)
          out << render_text(text) << line
          text = +''
          blank = false
          index += 1
          next
        end

        match = FENCE.match(raw)
        if match && opens?(match, lists.last || 0)
          finish, closed = closing_line(lines, index, match)
          out << render_text(text)
          text = +''
          out << if closed && diagram_fence?(match)
                   render_fence(lines, index, finish, match)
                 else
                   lines[index..finish].join
                 end
          index = finish + 1
          blank = false
          next
        end

        track_lists(lists, rest, blank)
        blank = rest.strip.empty?
        # a start marker no end marker follows is text
        in_custom = custom_open?(raw, false) && custom_end_after?(lines, index)
        text << line
        index += 1
      end
      out << render_text(text)
    end

    # Feed readers drop inline svg: a link to the entry instead
    def on_handle_feed(body, url)
      Feed::Fallback.diagrams(body, url, config['css']['class'])
    end

    # The text between code, with the diagrams between custom markers
    # rendered: code spans are hidden while looking for them
    def render_text(text)
      return text if text.empty?

      custom = self.config['syntax']['custom'][-2, 2]
      spans = []
      masked = text.gsub(CODE_SPAN) do
        spans << Regexp.last_match(0)
        "\u0000#{spans.size - 1}\u0000"
      end
      unmask = ->(value) { value.gsub(MASK) { spans[Regexp.last_match(1).to_i] } }
      pattern = /(?<!\\)(?:#{custom[0]})(?<code>[\s\S]*?)(?<!\\)(?:#{custom[1]})/
      masked = masked.gsub(pattern) do
        match = Regexp.last_match
        prefix = match.pre_match[/[^\n]*\z/]
        prefix = nil unless prefix.match?(CONTAINER)
        code = unmask.call(match[:code])
        code = strip_container(code, prefix.to_s, skip_first: true) if prefix
        self.handled = true
        # block form: the rendered svg can hold backslashes
        indent_lines(handle_plantuml(code, standalone: !prefix.nil?), prefix.to_s)
      end
      # escaped markers are shown as the markers
      unmask.call(masked.gsub(/\\(#{custom[0]}|#{custom[1]})/) { Regexp.last_match(1) })
    end

    # Whether a custom block is still open after the line: unescaped start
    # and end markers outside code spans, in order
    def custom_open?(line, open)
      custom = self.config['syntax']['custom'][-2, 2]
      line.gsub(CODE_SPAN, '').scan(/(?<!\\)(?:(?<start>#{custom[0]})|(?<end>#{custom[1]}))/) do
        open = !Regexp.last_match[:start].nil?
      end
      open
    end

    def custom_end_after?(lines, index)
      custom = self.config['syntax']['custom'][-2, 2]
      lines[(index + 1)..].join.match?(/(?<!\\)(?:#{custom[1]})/)
    end

    def render_fence(lines, open, close, match)
      prefix = "#{match[:quote]}#{match[:indent]}"
      body = lines[(open + 1)...close].join
      code = "\n#{strip_container(body, prefix, skip_first: false)}"
      self.handled = true
      ending = lines[close][/\r?\n\z/].to_s
      "#{prefix}#{indent_lines(handle_plantuml(code), prefix)}#{ending}"
    end

    def diagram_fence?(match)
      code_name = self.config['syntax']['code']
      match[:info].match?(/\A[ \t]*(?:#{code_name})(?=\s|\z)/)
    end

    # [last line of the fenced block opened at index, whether a fence
    # closes it]: an unclosed one ends with its blockquote, or the content
    def closing_line(lines, index, open)
      depth = open[:quote].count('>')
      base = width(open[:indent])
      ((index + 1)...lines.size).each do |i|
        raw = lines[i].chomp
        return [i - 1, false] if depth.positive? && raw[QUOTE].count('>') < depth

        match = FENCE.match(raw)
        next unless match
        next unless match[:fence][0] == open[:fence][0] && match[:fence].size >= open[:fence].size
        next unless match[:info].strip.empty? && match[:quote].count('>') == depth
        return [i, true] if width(match[:indent]) <= base + 3
      end
      [lines.size - 1, false]
    end

    # Lines indented as code (four columns past the list item they are in,
    # if any) after a blank line, or after such a line
    def indented_code?(rest, lists, blank)
      return @in_indented_code if rest.strip.empty?

      @in_indented_code = (blank || @in_indented_code) && width(rest[/\A[ \t]*/]) >= (lists.last || 0) + 4
    end

    def opens?(match, base)
      return false if width(match[:indent]) > base + 3

      # a backtick fence can't have a backtick in its info string
      !(match[:fence].start_with?('`') && match[:info].include?('`'))
    end

    # List items let fences be indented further; keep the content columns
    # of the open items. A line after a blank one closes the items it is
    # not indented into.
    def track_lists(lists, text, after_blank)
      return if text.strip.empty?

      indent = width(text[/\A[ \t]*/])
      item = LIST_ITEM.match(text)
      if item
        lists.pop while lists.any? && lists.last > indent
        lists << indent + item[2].size + [width(item[3]), 4].min
      elsif after_blank
        lists.pop while lists.any? && lists.last > indent
      end
    end

    def width(space)
      space.to_s.gsub("\t", '    ').size
    end

    # The code without the blockquote markers and indentation of the
    # container it is in (prefix: as on the opening line)
    def strip_container(code, prefix, skip_first:)
      depth = prefix.count('>')
      indent = width(prefix[/[ \t]*\z/])
      lines = code.split(/(?<=\n)/)
      lines.each_with_index.map do |line, i|
        next line if skip_first && i.zero?

        line.sub(/\A(?:[ ]{0,3}>[ ]?){0,#{depth}}/, '').sub(/\A[ ]{0,#{indent}}/, '')
      end.join
    end

    # Every line after the first in the container of the diagram
    def indent_lines(html, prefix)
      return html if prefix.empty?

      html.gsub(/\n(?!\z)/) { "\n#{prefix}" }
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
          return source_block(code, standalone)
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

    # The source as a fenced code block, as markdown
    def source_block(code, standalone)
      longest = code.scan(/`+/).map(&:size).max || 0
      fence = '`' * [3, longest + 1].max
      block = "#{fence}plantuml\n#{code}\n#{fence}"
      standalone ? block : "\n\n#{block}\n\n"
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
