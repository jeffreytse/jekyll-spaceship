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

    # a backslash before an ordered list number, e.g. "\\1. "
    ORDERED_LIST_ESCAPE = /(?<!\\)\\(?=\d+\.)/

    # \== keeps two equals signs as text
    HIGHLIGHT_ESCAPE = /(?<!\\)\\==/

    # == opens a highlight before text and closes it after text, and is
    # no part of a longer run of =
    HIGHLIGHT_OPEN = /(?<!=)==(?=[^\s=]|\z)/
    HIGHLIGHT_CLOSE = /(?<=[^\s=])==(?!=)/
    # a closer at the start of a text node follows an element, e.g. **b**
    HIGHLIGHT_CLOSE_AFTER_ELEMENT = /\A==(?!=)/

    # no highlight in code, or in elements holding no Markdown text
    HIGHLIGHT_SKIPPED = %w(code pre kbd samp script style textarea mark svg math).freeze
    # elements a highlight can span, e.g. ==**bold** and [link](/x)==
    HIGHLIGHT_INLINE = %w(a abbr b bdi bdo cite data del dfn em i img ins q
                          s small span strong sub sup time u wbr code kbd samp).freeze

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

      # the backslash before an ordered list number becomes an invisible
      # separator, so the number isn't taken as a list marker
      content = content.gsub(ORDERED_LIST_ESCAPE) do
        self.handled = true
        '&#8291;'
      end
      return content unless highlight?

      # an escaped == is split by an empty comment, so no highlight starts
      # or ends there
      content.gsub(HIGHLIGHT_ESCAPE) do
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

        nil while highlight_next(parent)
      end
    end

    # Wrap the first ==...== among the element's children in <mark>;
    # false when there is none
    def highlight_next(parent)
      children = parent.children.to_a
      children.each_with_index do |node, index|
        next unless node.text?

        text = node.content
        pos = 0
        while (open = HIGHLIGHT_OPEN.match(text, pos))
          start = open.begin(0)
          # at the end of the text, an element must follow, e.g. **b**
          break if start + 2 == text.size && !node.next_sibling&.element?

          close = HIGHLIGHT_CLOSE.match(text, start + 3)
          return wrap_in_node(node, start, close.begin(0)) if close

          last, close = find_closing(children, index)
          return wrap_across(node, start, last, close.begin(0)) if last

          pos = start + 1
        end
      end
      false
    end

    # The first later text node holding a closer, with only inline
    # elements on the way, and the closer
    def find_closing(children, index)
      children[(index + 1)..].each do |node|
        if node.text?
          close = closer_in(node)
          return [node, close] if close
        elsif !node.comment?
          return unless node.element? && HIGHLIGHT_INLINE.include?(node.name)
        end
      end
      nil
    end

    def closer_in(node)
      text = node.content
      after_element = node.previous_sibling&.element?
      (after_element && text.match(HIGHLIGHT_CLOSE_AFTER_ELEMENT)) || text.match(HIGHLIGHT_CLOSE)
    end

    # ==...== within one text node
    def wrap_in_node(node, start, stop)
      text = node.content
      mark = new_mark(node)
      mark.add_child(node.document.create_text_node(text[(start + 2)...stop]))
      add_text_before(node, text[0...start])
      add_text_after(node, text[(stop + 2)..])
      node.replace(mark)
      self.handled = true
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
      self.handled = true
    end

    def new_mark(node)
      node.document.create_element('mark')
    end

    def add_text_before(node, text)
      node.add_previous_sibling(node.document.create_text_node(text)) unless text.empty?
    end

    def add_text_after(node, text)
      node.add_next_sibling(node.document.create_text_node(text)) unless text.empty?
    end
  end
end
