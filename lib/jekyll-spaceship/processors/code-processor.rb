# frozen_string_literal: true

module Jekyll::Spaceship
  # Code block titles: a fence like ```yaml title="_config.yml" gets a
  # title bar above the code, as in MkDocs and Docusaurus.
  #
  # Kramdown drops the rest of the fence line after the language, so the
  # markdown stage takes the title out of the fence line and hands it to
  # the html stage as an attribute list after the block; the html stage
  # wraps the block with the title.
  class CodeProcessor < Processor
    # the fence lines must be seen, which the code exclusion would hide
    exclude :none

    def self.config
      {
        # add the default styles to pages with titled code blocks
        'css' => true,
        # class of the title bar; the block and title are wrapped in a
        # div.code-block
        'class' => 'code-title'
      }
    end

    WRAPPER_CLASS = 'code-block'

    # set by the markdown stage on the code block, read by the html stage
    ATTRIBUTE = 'data-spaceship-code-title'

    # blockquote markers, indentation, the fence and its info string
    FENCE = /\A(?<quote>(?:[ ]{0,3}>[ ]?)*)(?<indent>[ \t]*)(?<fence>`{3,}|~{3,})(?<info>.*)\z/.freeze
    TITLE = /(?:\A|[ \t])title=(?:"([^"]*)"|'([^']*)')/.freeze
    LIST_ITEM = /\A([ \t]*)([*+-]|\d{1,9}[.)])([ \t]+)\S/.freeze

    def markdown_may_apply?(content)
      content.include?('title=')
    end

    def html_may_apply?(html)
      html.include?(ATTRIBUTE)
    end

    def on_handle_markdown(content)
      lines = content.lines
      titled_fences(lines).reverse_each do |open, close, title|
        lines[open] = without_title(lines[open])
        lines.insert(close + 1, attribute_list(lines[close], title))
      end
      lines.join
    end

    def on_handle_html_document(doc)
      root = Html.body(doc) || doc
      root.css("[#{ATTRIBUTE}]").each do |node|
        title = CGI.unescape(node[ATTRIBUTE])
        node.remove_attribute(ATTRIBUTE)
        wrap(node, title)
        self.handled = true
      end
      add_css(doc) if handled && config['css'] != false
    end

    # The title bar is styled on the page: a bold line in a feed reader
    def on_handle_feed(body, _url)
      body.css("div.#{WRAPPER_CLASS} > div.#{prefix}").each do |bar|
        paragraph = body.document.create_element('p')
        paragraph.add_child(body.document.create_element('strong', bar.text))
        bar.replace(paragraph)
      end
    end

    private

    # [opening line, closing line, title] of each closed fence with a title,
    # skipping fences inside other fences and indented code
    def titled_fences(lines)
      found = []
      open = nil
      lists = []
      blank = true
      lines.each_with_index do |line, index|
        text = line.chomp
        match = FENCE.match(text)
        if open
          if closes?(open, match)
            found << [open[:line], index, open[:title]] if open[:title]
            open = nil
            blank = false
          end
          next
        end

        rest = text.sub(/\A(?:[ ]{0,3}>[ ]?)*/, '')
        track_lists(lists, rest, blank)
        blank = rest.strip.empty?
        next unless match && opens?(match, lists.last || 0)

        open = {
          line: index,
          char: match[:fence][0],
          size: match[:fence].size,
          depth: match[:quote].count('>'),
          base: lists.last || 0,
          title: title(match[:info])
        }
      end
      found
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

    def opens?(match, base)
      return false if width(match[:indent]) > base + 3
      # a backtick fence can't have a backtick in its info string
      !(match[:fence].start_with?('`') && match[:info].include?('`'))
    end

    def closes?(open, match)
      match &&
        match[:fence][0] == open[:char] &&
        match[:fence].size >= open[:size] &&
        match[:info].strip.empty? &&
        match[:quote].count('>') == open[:depth] &&
        width(match[:indent]) <= open[:base] + 3
    end

    def title(info)
      match = TITLE.match(info)
      return if match.nil?

      title = match[1] || match[2]
      title.strip.empty? ? nil : title
    end

    def width(space)
      space.to_s.gsub("\t", '    ').size
    end

    def without_title(line)
      ending = line[/\r?\n\z/].to_s
      text = line.chomp
      match = FENCE.match(text)
      "#{text[0...match.begin(:info)]}#{match[:info].sub(TITLE, '').rstrip}#{ending}"
    end

    # An attribute list for the block, indented as its closing fence; the
    # title is url-encoded so no Markdown or Liquid in it is read
    def attribute_list(close, title)
      ending = close[/\r?\n\z/]
      prefix = close[/\A(?:[ ]{0,3}>[ ]?)*[ \t]*/]
      list = "#{prefix}{: #{ATTRIBUTE}=\"#{CGI.escape(title)}\"}"
      ending ? "#{list}#{ending}" : "\n#{list}"
    end

    def wrap(node, title)
      doc = node.document
      wrapper = doc.create_element('div')
      wrapper['class'] = WRAPPER_CLASS
      bar = doc.create_element('div')
      bar['class'] = prefix
      bar.content = title
      node.add_previous_sibling(wrapper)
      wrapper.add_child(bar)
      wrapper.add_child(node)
    end

    def prefix
      config['class'].to_s.empty? ? 'code-title' : config['class'].to_s
    end

    # Before the site's own styles, so they can override these
    def add_css(doc)
      head = doc.at('head')
      return if head.nil? || head.at("style[data-spaceship='code']")

      style = doc.create_element('style', css)
      style['data-spaceship'] = 'code'
      first = head.at('link[rel~="stylesheet"], style')
      first ? first.add_previous_sibling(style) : head.add_child(style)
    end

    def css
      w = ".#{WRAPPER_CLASS}"
      t = "#{w}>.#{prefix}"
      "#{w}{margin:0 0 1rem}" \
        "#{t}{padding:.375rem 1rem;font-family:ui-monospace,SFMono-Regular,Menlo,Consolas,monospace;" \
        "font-size:85%;line-height:1.5;color:#1f2328;background:#f6f8fa;" \
        "border:1px solid #d1d9e0;border-bottom:0;border-radius:6px 6px 0 0}" \
        "#{t}+*,#{t}+* pre{margin-top:0;border-top-left-radius:0;border-top-right-radius:0}" \
        "#{w}>:last-child{margin-bottom:0}" \
        "@media (prefers-color-scheme:dark){#{t}{color:#f0f6fc;background:#151b23;border-color:#3d444d}}"
    end
  end
end
