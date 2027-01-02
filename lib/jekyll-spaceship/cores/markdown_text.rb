# frozen_string_literal: true

require 'kramdown'
require 'strscan'

module Jekyll::Spaceship
  # The parts of markdown that kramdown reads as markdown, so a processor
  # rewriting markdown text (MathjaxProcessor) leaves the rest as written:
  # indented and fenced code, link and image destinations, reference
  # definitions, autolinks, and block html whose content kramdown keeps
  # raw (all of it, unless markdown="1" or kramdown's parse_block_html).
  #
  #   MarkdownText.new(content).escape { |text| text.gsub(...) }
  #
  # The block gets the content with each part left out replaced by a
  # marker, which it keeps as it is; the parts are put back after. The
  # lines are read as kramdown reads them, closely enough for these parts,
  # without parsing the whole document.
  class MarkdownText
    HTML = Kramdown::Parser::Html::Constants
    MARKER = /\u0002(\d+)\u0003/.freeze
    QUOTE = /\A(?: {0,3}>[ ]?)*/.freeze
    FENCE = /\A(`{3,}|~{3,})/.freeze
    LIST_ITEM = /\A(?:[*+-]|\d+\.)(?:[ \t]+|(?=\n|\z))/.freeze
    THEMATIC_BREAK = /\A([*_-])(?:[ \t]*\1){2,}[ \t]*$/.freeze
    SETEXT_UNDERLINE = /\A(?:=+|-+)[ \t]*$/.freeze
    REFERENCE = /\A\[(?!\^)[^\]\n]+\]:/.freeze
    BLOCK_TAG = /#{HTML::HTML_TAG_RE}/.freeze
    CLOSE_TAG = /#{HTML::HTML_TAG_CLOSE_RE}/.freeze
    MARKDOWN_ATTRIBUTE = /(?:\A|\s)markdown\s*=\s*(?:"([^"]*)"|'([^']*)'|([\w-]+))/i.freeze
    # a fenced block the code exclusion hid (Processor#pre_exclude)
    CODE_MARKER = /\A<!JEKYLL@\d+@(\d+)>/.freeze
    # an inline link or image destination, with its title
    LINK_DESTINATION = /
      \]\([ \t]*
      (?:<[^<>\n]*>|(?:[^\s()\\]|\\.|\((?:[^\s()\\]|\\.)*\))*)
      (?:[ \t]+(?:"[^"\n]*"|'[^'\n]*'|\([^()\n]*\)))?
      [ \t]*\)
    /x.freeze
    AUTOLINK = /<[a-z][a-z\d+.-]*:[^\s<>]*>/i.freeze

    # parse_block_html: kramdown's option of that name. code: what
    # Processor#pre_exclude hid, to tell fenced code from inline code.
    def initialize(content, parse_block_html: false, code: nil)
      @content = content
      @parse_block_html = parse_block_html
      @code = code || []
    end

    def escape
      @store = []
      text = protect_blocks(@content)
      text = text.gsub(Regexp.union(LINK_DESTINATION, AUTOLINK)) { |part| mark(part) }
      restore(yield(text))
    end

    private

    def mark(part)
      @store << part
      "\u0002#{@store.size - 1}\u0003"
    end

    # Markers can hold markers: put back until there are none
    def restore(text)
      text = text.gsub(MARKER) { @store[Regexp.last_match(1).to_i] } while text.match?(MARKER)
      text
    end

    def protect_blocks(content)
      ranges = block_ranges(content)
      return content if ranges.empty?

      text = +''
      last = 0
      ranges.each do |from, to|
        text << content.byteslice(last...from) << mark(content.byteslice(from...to))
        last = to
      end
      text << content.byteslice(last, content.bytesize - last)
    end

    # [from, to) offsets of what kramdown doesn't read as markdown, in order.
    # Offsets count bytes, as StringScanner#pos does, not characters.
    def block_ranges(content)
      @ranges = []
      @lines = StringScanner.new(content)
      @tags = StringScanner.new(content)
      @prev = :blank # :blank, :para, :code or :block
      @list = nil # the content indent of the list item being read
      fence = nil
      until @lines.eos?
        start = @lines.pos
        line = @lines.scan_until(/\n|\z/)
        body = line.sub(QUOTE, '')
        body_start = start + line.bytesize - body.bytesize
        if fence
          @ranges << [start, @lines.pos]
          fence = nil if body.match?(/\A {0,3}#{Regexp.escape(fence[0])}{#{fence.size},}[ \t]*$/)
          @prev = :block
        elsif body.strip.empty?
          @prev = :blank
        else
          fence = read_line(body, body_start, start)
        end
      end
      @ranges
    end

    # Reads a line that isn't blank; the fence it opens, if any
    def read_line(body, body_start, start)
      indent = indent(body)
      if indent >= (@list || 0) + 4
        # code, unless it continues a paragraph
        if @prev != :para
          @ranges << [start, @lines.pos]
          @prev = :code
        end
        return
      end

      inner = body.lstrip
      inner_start = body_start + body.bytesize - inner.bytesize
      @list = nil if @list && @prev == :blank && indent < @list && !inner.match?(LIST_ITEM)
      if (fence = inner[FENCE]) && !(fence.start_with?('`') && inner.match?(/\A`+[^`\n]*`/))
        @ranges << [start, @lines.pos]
        @prev = :block
        return fence
      end

      read_block(inner, inner_start, indent)
      nil
    end

    def read_block(inner, inner_start, indent)
      @prev =
        if inner.start_with?('<!--') && (close = comment_end(inner_start + 4))
          raw(inner_start, close)
        elsif inner.start_with?('<') && (tag = block_tag(inner_start))
          tag
        elsif inner.match?(REFERENCE)
          @ranges << [inner_start, inner_start + inner.chomp.bytesize]
          :block
        elsif (item = inner[LIST_ITEM]) && !inner.match?(THEMATIC_BREAK)
          @list = indent + item.size
          :para
        elsif fenced_code?(inner) || inner.start_with?('#') || inner.match?(THEMATIC_BREAK) ||
              (@prev == :para && inner.match?(SETEXT_UNDERLINE))
          :block
        else
          :para
        end
    end

    # A block html tag at from: its raw content is left out
    def block_tag(from)
      @tags.pos = from
      if @tags.scan(BLOCK_TAG)
        name = @tags[1]
        return if HTML::HTML_SPAN_ELEMENTS.include?(name.downcase)

        closed = @tags[4] || HTML::HTML_ELEMENTS_WITHOUT_BODY.include?(name.downcase)
        if !closed && content_model(name, @tags[2]) == :raw
          return raw(from, raw_end(name, @tags.pos))
        end

        rest_of_line(@tags.pos)
        :block
      elsif @tags.scan(CLOSE_TAG)
        HTML::HTML_SPAN_ELEMENTS.include?(@tags[1].downcase) ? nil : :block
      end
    end

    def content_model(name, attributes)
      name = name.downcase
      return :raw if %w(script style).include?(name)

      markdown = attributes.to_s.match(MARKDOWN_ATTRIBUTE)
      value = markdown && (markdown[1] || markdown[2] || markdown[3])
      case value
      when '0' then :raw
      when '1' then HTML::HTML_CONTENT_MODEL.fetch(name, :raw)
      when 'span', 'block' then value.to_sym
      else @parse_block_html ? HTML::HTML_CONTENT_MODEL.fetch(name, :raw) : :raw
      end
    end

    # Where the element opened before from ends: after its end tag, or at
    # the end of the content when it has none, as kramdown reads it
    def raw_end(name, from)
      tag = /<(\/?)#{Regexp.escape(name)}(?=[\s\/>])[^>]*>/i
      depth = 1
      @tags.pos = from
      while @tags.scan_until(tag)
        if @tags[1] == '/'
          depth -= 1
          return @tags.pos if depth.zero?
        elsif !@tags.matched.end_with?('/>')
          depth += 1
        end
      end
      @tags.string.bytesize
    end

    # Where the comment opened before from ends: after its -->
    def comment_end(from)
      @tags.pos = from
      @tags.skip_until(/-->/) && @tags.pos
    end

    # Leaves out [from, to); what follows on the line is a paragraph
    def raw(from, to)
      @ranges << [from, to]
      rest_of_line(to).strip.empty? ? :block : :para
    end

    def rest_of_line(from)
      @lines.pos = from
      @lines.scan_until(/\n|\z/) || ''
    end

    def fenced_code?(inner)
      id = inner[CODE_MARKER, 1]
      part = id && @code[id.to_i]
      part.is_a?(String) && part.start_with?('```') && part.include?("\n")
    end

    # Columns of leading white space, a tab reaching the next multiple of 4
    def indent(body)
      column = 0
      body.each_char do |char|
        case char
        when ' ' then column += 1
        when "\t" then column += 4 - (column % 4)
        else break
        end
      end
      column
    end
  end
end
