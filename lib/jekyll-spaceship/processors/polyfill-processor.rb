# frozen_string_literal: true

module Jekyll::Spaceship
  class PolyfillProcessor < Processor
    priority :high

    def self.config
      {
        # ==text== highlights text with <mark>
        'highlight' => true
      }
    end

    # A backslash before a number where an ordered list could start: at the
    # start of a line, after indentation, blockquote markers and a list
    # marker, and before a space or the end of the line, e.g. "\\1. ".
    # Group 1: what comes before it, group 2: the number.
    ORDERED_LIST_ESCAPE = /^((?:[ \t]*>)*[ \t]*(?:(?:[-+*]|\d{1,9}[.)])[ \t]+)?)\\(\d+)\.(?=[ \t]|$)/

    # \== keeps two equals signs as text
    HIGHLIGHT_ESCAPE = /(?<!\\)\\==/

    # Markdown that the default exclusions (code spans, ``` blocks, math,
    # Liquid) don't hide, where the escapes are left as written: code, html,
    # and text that becomes an attribute (alt text, link targets and titles,
    # definitions and attribute lists)
    PROTECTED = [
      # ~~~ code blocks, in blockquotes and lists too
      /^[ \t>]*(~{3,})[^\n]*\n[\s\S]*?(?:^[ \t>]*\1~*[ \t]*$|\z)/,
      # display math across lines, which the exclusions leave
      /(?<!\\)\$\$[\s\S]*?(?<!\\)\$\$/,
      /<!--[\s\S]*?-->/,
      %r{<(pre|code|kbd|samp|script|style|textarea)\b[^>]*>[\s\S]*?</\1\s*>}i,
      # tags, within a paragraph, and autolinks
      %r{</?[A-Za-z][\w:-]*(?:\s(?:[^<>\n]|\n(?![ \t]*\n))*)?/?>},
      /<[A-Za-z][\w+.-]*:[^\s<>]*>/,
      # image alt text
      /!\[[^\]\n]*\]/,
      # link and image targets and titles
      /\]\([^)\n]*\)/,
      # link reference and abbreviation definitions
      /^[ \t]{0,3}\*?\[[^\]\n]+\]:[^\n]*/,
      # attribute lists and extensions
      /\{:[^}\n]*\}/
    ].freeze

    # An html block, whose text kramdown leaves as it is (no markdown in it)
    HTML_BLOCK = %r{
      ^[ ]{0,3}<(address|article|aside|blockquote|center|details|dialog|div|dl|fieldset|figure|footer|form|header|main|nav|section|table)\b
      (?![^>]*\bmarkdown=)[^>]*>[\s\S]*?(?:</\1\s*>|\z)
    }xi.freeze

    # A list item and the indentation of its text
    LIST_ITEM = /\A((?:[-+*]|\d{1,9}[.)])(?: {1,4}|\t|$))/

    # == opens a highlight before text and closes it after text, and is
    # no part of a longer run of =
    HIGHLIGHT_OPEN = /==(?=[^\s=]|\z)/
    HIGHLIGHT_CLOSE = /(?<=[^\s=])==(?!=)/
    # a closer at the start of a text node follows an element, e.g. **b**
    HIGHLIGHT_CLOSE_AFTER_ELEMENT = /\A==(?!=)/

    # no highlight in code, or in elements holding no Markdown text
    HIGHLIGHT_SKIPPED = %w(code pre kbd samp script style textarea mark svg math).freeze
    # elements a highlight can span, e.g. ==**bold** and [link](/x)==
    HIGHLIGHT_INLINE = %w(a abbr b bdi bdo br cite data del dfn em i img ins q
                          s small span strong sub sup time u wbr code kbd samp).freeze

    # Math in text, which MathJax typesets and no highlight reaches into:
    # $$...$$, \(...\), \[...\] and $...$, whose $ touch the math (so a
    # price is no delimiter). \$ is a dollar sign. NUL stands for an
    # element no math spans.
    MATH = /
      (?<!\\)\$\$[^\u0000]+?(?<!\\)\$\$ |
      \\\([^\u0000]+?\\\) |
      \\\[[^\u0000]+?\\\] |
      (?<![\\$])\$(?=[^\s$])[^\u0000$]*?(?<![\s\\])\$(?!\d)
    /x.freeze
    NO_MATH = "\u0000"

    # Hiding code, math and liquid can't create a match (a hidden span
    # ends with its closing delimiter), so a match must exist up front
    def markdown_may_apply?(content)
      content.match?(ORDERED_LIST_ESCAPE) || (highlight? && content.include?('\\=='))
    end

    def html_may_apply?(html)
      highlight? && html.include?('==')
    end

    def highlight?
      config['highlight'] != false
    end

    def on_handle_markdown(content)
      return content unless content.include?('\\')

      escapes = [ORDERED_LIST_ESCAPE]
      escapes << HIGHLIGHT_ESCAPE if highlight? && content.include?('\\==')
      return content unless escapes.any? { |regex| content.match?(regex) }

      content = escape_ordered_lists(content)
      return content unless escapes.include?(HIGHLIGHT_ESCAPE)

      # an escaped == is split by an empty comment, so no highlight starts
      # or ends there; kramdown leaves the comment in the html
      protected = protected_ranges(content)
      content.gsub(HIGHLIGHT_ESCAPE) do
        next Regexp.last_match(0) if covered?(protected, Regexp.last_match.begin(0))

        self.handled = true
        '=<!---->='
      end
    end

    def on_handle_html_document(doc)
      return unless highlight?

      body = Html.body(doc)
      return if body.nil?

      parents = body.xpath('.//text()').filter_map do |text|
        text.parent if text.content.include?('==')
      end
      parents.uniq.each do |parent|
        next if parent.ancestors.any? { |node| HIGHLIGHT_SKIPPED.include?(node.name) }
        next if HIGHLIGHT_SKIPPED.include?(parent.name)

        Highlighter.new(parent).run.reverse_each do |wrap|
          wrap.size == 3 ? wrap_in_node(*wrap) : wrap_across(*wrap)
          self.handled = true
        end
      end
    end

    private

    # The backslash before an ordered list number moves after it, as
    # kramdown escapes a list marker: \1. becomes 1\. In an html block,
    # where kramdown leaves the text as it is, the dot becomes &#46;
    def escape_ordered_lists(content)
      return content unless content.match?(ORDERED_LIST_ESCAPE)

      protected = protected_ranges(content)
      html = merge(ranges_of(content, HTML_BLOCK))
      content.gsub(ORDERED_LIST_ESCAPE) do
        match = Regexp.last_match
        pos = match.begin(0) + match[1].size
        next match[0] if covered?(protected, pos)

        self.handled = true
        "#{match[1]}#{match[2]}#{covered?(html, pos) ? '&#46;' : '\\.'}"
      end
    end

    # Sorted, merged ranges of the content that is left as written
    def protected_ranges(content)
      ranges = PROTECTED.flat_map { |regex| ranges_of(content, regex) }
      merge(ranges + indented_code(content))
    end

    def ranges_of(content, regex)
      content.to_enum(:scan, regex).map { Regexp.last_match.begin(0)...Regexp.last_match.end(0) }
    end

    def merge(ranges)
      ranges.sort_by(&:begin).each_with_object([]) do |range, merged|
        last = merged.last
        if last && range.begin <= last.end
          merged[-1] = last.begin...[last.end, range.end].max
        else
          merged << range
        end
      end
    end

    def covered?(ranges, pos)
      range = ranges.bsearch { |r| r.end > pos }
      !range.nil? && range.begin <= pos
    end

    # Indented code blocks: lines indented 4 columns more than the list
    # item they are in (if any), starting after a blank line
    def indented_code(content)
      ranges = []
      offset = 0
      blank = true
      code = false
      list = nil
      content.each_line do |line|
        size = line.size
        if line.strip.empty?
          blank = true
          offset += size
          next
        end
        indent = line[/\A[ \t]*/]
        column = indent.each_char.reduce(0) { |col, char| char == "\t" ? (col / 4 + 1) * 4 : col + 1 }
        if column >= (list || 0) + 4 && (code || blank)
          code = true
          ranges << (offset...offset + size)
        else
          code = false
          item = line[indent.size..].match(LIST_ITEM)
          if item && (column <= 3 || list)
            list = column + item[1].rstrip.size + 1
          elsif blank && column < (list || 0)
            list = nil
          end
        end
        blank = false
        offset += size
      end
      ranges
    end

    # The highlights among the children of an element, in order, found
    # in one pass over its text: [node, start, stop] within one text node,
    # [first, start, last, stop] across nodes
    class Highlighter
      def initialize(parent)
        @children = parent.children.to_a
        @math = math_ranges
        @closers = {}
        @following = {}
      end

      def run
        wraps = []
        index = 0
        pos = 0
        while index < @children.size
          node = @children[index]
          open = node.text? ? opener(index, pos) : nil
          if open.nil?
            index += 1
            pos = 0
            next
          end

          close = closers(index).bsearch { |c| c >= open + 3 }
          if close
            wraps << [node, open, close]
            pos = close + 2
            next
          end

          last, close = following(index)
          if last
            wraps << [node, open, @children[last], close]
            index = last
            pos = close + 2
            next
          end

          pos = open + 1
        end
        wraps
      end

      private

      # The first opener at or after pos; == right after the closer of a
      # highlight may open the next one
      def opener(index, pos)
        node = @children[index]
        text = node.content
        start = pos
        while (match = HIGHLIGHT_OPEN.match(text, pos))
          open = match.begin(0)
          pos = open + 1
          next if open > start && text[open - 1] == '='
          next if math?(index, open)
          # at the end of the text, an element must follow, e.g. **b**
          return nil if open + 2 == text.size && !node.next_sibling&.element?

          return open
        end
        nil
      end

      # Positions of the closers in a text node
      def closers(index)
        @closers[index] ||= begin
          node = @children[index]
          text = node.content
          found = text.to_enum(:scan, HIGHLIGHT_CLOSE).map { Regexp.last_match.begin(0) }
          found.unshift(0) if node.previous_sibling&.element? && text.match?(HIGHLIGHT_CLOSE_AFTER_ELEMENT)
          found.reject { |pos| math?(index, pos) }
        end
      end

      # The first later text node holding a closer, with only inline
      # elements on the way, and the closer
      def following(index)
        visited = []
        result = nil
        while index < @children.size
          if @following.key?(index)
            result = @following[index]
            break
          end
          visited << index
          index += 1
          node = @children[index]
          break if node.nil?

          if node.text?
            close = closers(index).first
            break result = [index, close] if close
          elsif !node.comment?
            break unless node.element? && HIGHLIGHT_INLINE.include?(node.name)
          end
        end
        # what follows a node passed on the way is the same
        visited.each { |passed| @following[passed] = result }
        result
      end

      # Math ranges in the text of the children, and where each text
      # node starts in it
      def math_ranges
        @offsets = []
        text = +''
        @children.each_with_index do |node, index|
          @offsets[index] = text.size
          if node.text?
            text << node.content
          elsif node.element? && HIGHLIGHT_INLINE.include?(node.name) && !HIGHLIGHT_SKIPPED.include?(node.name)
            text << node.content
          elsif !node.comment?
            text << NO_MATH
          end
        end
        return [] unless text.include?('$') || text.include?('\\(') || text.include?('\\[')

        text.to_enum(:scan, MATH).map { Regexp.last_match.begin(0)...Regexp.last_match.end(0) }
      end

      # Whether the == at pos in a text node touches math
      def math?(index, pos)
        return false if @math.empty?

        start = @offsets[index] + pos
        range = @math.bsearch { |r| r.end > start }
        !range.nil? && range.begin <= start + 1
      end
    end

    # ==...== within one text node, which keeps the text before it
    def wrap_in_node(node, start, stop)
      text = node.content
      add_text_after(node, text[(stop + 2)..])
      mark = new_mark(node)
      mark.add_child(node.document.create_text_node(text[(start + 2)...stop]))
      node.add_next_sibling(mark)
      node.content = text[0...start]
      node.remove if node.content.empty?
    end

    # == in `first` at `start` to == in `last` at `stop`, holding the
    # nodes between them
    def wrap_across(first, start, last, stop)
      opened = first.content[(start + 2)..]
      closed = last.content[0...stop]
      mark = new_mark(first)
      first.add_next_sibling(mark)
      mark.add_child(mark.next_sibling) until mark.next_sibling.equal?(last)
      mark.prepend_child(first.document.create_text_node(opened)) unless opened.empty?
      mark.add_child(first.document.create_text_node(closed)) unless closed.empty?
      first.content = first.content[0...start]
      last.content = last.content[(stop + 2)..]
      [first, last].each { |node| node.remove if node.content.empty? }
    end

    def new_mark(node)
      node.document.create_element('mark')
    end

    def add_text_after(node, text)
      node.add_next_sibling(node.document.create_text_node(text)) unless text.empty?
    end
  end
end
