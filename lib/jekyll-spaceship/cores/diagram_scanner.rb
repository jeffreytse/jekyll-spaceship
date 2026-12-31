# frozen_string_literal: true

module Jekyll::Spaceship
  # Finds the diagrams of a diagram processor in markdown: fenced blocks
  # named config['syntax']['code'] and text between the markers of
  # config['syntax']['custom']. Code is never a diagram: code spans, other
  # fenced blocks and indented code are left as they are, markers and all.
  # Fences can use backticks or tildes, and diagrams can be in blockquotes,
  # alerts and list items: their container's prefixes are taken off the
  # diagram and put back on what replaces it.
  #
  # The processor implements render_diagram(code, standalone:): the html
  # (or markdown) for the diagram's code, which starts with a newline for a
  # fenced block. standalone: whether the diagram is a block of its own,
  # rather than inside a line of text.
  module DiagramScanner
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

    def markdown_may_apply?(content)
      syntax = self.config['syntax']
      markers = [syntax['code'], *syntax['custom'][-2, 2]].map(&:to_s)
      # markers are used inside regexps: one with regexp syntax can't be
      # looked for as plain text
      return true unless markers.all? { |m| Regexp.escape(m) == m }

      markers.any? { |m| content.include?(m) }
    end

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
        indent_lines(render_diagram(code, standalone: !prefix.nil?), prefix.to_s)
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

    # What follows the fence name (attributes, a title) isn't the diagram's
    def render_fence(lines, open, close, match)
      prefix = "#{match[:quote]}#{match[:indent]}"
      body = lines[(open + 1)...close].join
      code = "\n#{strip_container(body, prefix, skip_first: false)}"
      self.handled = true
      ending = lines[close][/\r?\n\z/].to_s
      "#{prefix}#{indent_lines(render_diagram(code, standalone: true), prefix)}#{ending}"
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

    # The source as a fenced code block of the language, as markdown
    def source_block(code, standalone, language)
      longest = code.scan(/`+/).map(&:size).max || 0
      fence = '`' * [3, longest + 1].max
      block = "#{fence}#{language}\n#{code}\n#{fence}"
      standalone ? block : "\n\n#{block}\n\n"
    end
  end
end
