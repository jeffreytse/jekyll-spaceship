# frozen_string_literal: true

require 'digest'

module Jekyll::Spaceship
  # Content tabs, written as in MkDocs (pymdownx.tabbed): a line
  # `=== "Label"` followed by Markdown indented four spaces. Consecutive
  # tab blocks form one group, `===!` starts a new group and `===+` picks
  # the tab shown first. Groups become radio inputs, labels and Kramdown
  # `markdown="1"` blocks, so they work without JavaScript.
  class TabsProcessor < Processor
    # before other markdown stages, which then see de-indented content
    priority :highest

    # fences are tracked here: hiding them would also hide the
    # indentation of code in a tab, which has to be removed
    exclude :none

    def self.config
      {
        # add the default styles to pages with tabs
        'css' => true,
        # class of a tab group; its parts add -labels, -content, -block
        'class' => 'tabbed'
      }
    end

    # `=== "Label"`, `===! "Label"` (new group), `===+ "Label"` (selected)
    MARKER = /\A( *)===([!+]{0,2})[ \t]+"(.*)"[ \t]*\n?\z/
    MAY_APPLY = /^[ \t]*===[!+]{0,2}[ \t]+"/
    FENCE = /\A( *)(`{3,}|~{3,})/
    LIQUID_BLOCK = /\A[ \t]*\{%-?[ \t]*(highlight|raw|comment)\b/
    LIST_ITEM = /\A( *)(?:[-*+]|\d{1,9}[.)])( +|\z)/
    MAX_LIST_INDENT = 3

    def markdown_may_apply?(content)
      content.match?(MAY_APPLY)
    end

    def html_may_apply?(html)
      html.include?('data-tabs="')
    end

    def on_handle_markdown(content)
      @groups = 0
      @id_prefix = id_prefix
      transform(content)
    end

    def on_handle_html_document(doc)
      root = Html.body(doc) || doc
      counts = root.css("div.#{prefix}[data-tabs]").map { |set| set['data-tabs'].to_i }
      return if counts.empty?

      add_css(doc, counts.max) if config['css'] != false
      self.handled = true
    end

    # Feed readers have no tabs: each tab becomes a heading and its content
    def on_handle_feed(body, _url)
      p = prefix
      body.css("div.#{p}[data-tabs]").each do |group|
        labels = group.css("> div.#{p}-labels > label").map(&:text)
        group.css("> div.#{p}-content > div.#{p}-block").each_with_index do |block, index|
          group.add_previous_sibling(body.document.create_element('h4', labels[index].to_s))
          group.add_previous_sibling(block.children)
        end
        group.remove
      end
    end

    private

    def prefix
      config['class'].to_s.empty? ? 'tabbed' : config['class'].to_s
    end

    # ids stay unique when several pages end up on one page (e.g. posts
    # listed with their content)
    def id_prefix
      path = page.respond_to?(:relative_path) ? page.relative_path.to_s : ''
      path.empty? ? "__#{prefix}" : "__#{prefix}_#{Digest::MD5.hexdigest(path)[0, 6]}"
    end

    def transform(text)
      lines = text.lines
      out = []
      i = 0
      fence = nil
      liquid = nil
      while i < lines.size
        line = lines[i]
        if fence
          fence = nil if closes_fence?(line, fence)
        elsif liquid
          liquid = nil if line.match?(/\{%-?[ \t]*end#{liquid}[ \t]*-?%\}/)
        elsif (match = line.match(FENCE))
          fence = match[2]
        elsif (match = line.match(LIQUID_BLOCK))
          liquid = match[1] unless line.match?(/\{%-?[ \t]*end#{match[1]}[ \t]*-?%\}/)
        elsif (marker = tab_marker(lines, i))
          i = render_group(lines, i, marker, out)
          next
        end
        out << line
        i += 1
      end
      out.join
    end

    def closes_fence?(line, fence)
      match = line.match(/\A *(`{3,}|~{3,})[ \t]*$/)
      match && match[1][0] == fence[0] && match[1].size >= fence.size
    end

    # The marker on line i, if it starts a tab block where it stands: at
    # the margin, or inside a list item (not in an indented code block)
    def tab_marker(lines, i)
      match = lines[i].match(MARKER)
      return nil if match.nil?

      indent = match[1].size
      return nil if indent > MAX_LIST_INDENT && !in_list_item?(lines, i, indent)

      { indent: indent, flags: match[2], label: match[3] }
    end

    def in_list_item?(lines, i, indent)
      (i - 1).downto(0) do |j|
        line = lines[j]
        next if line.strip.empty?

        current = line[/\A */].size
        next if current >= indent

        item = line.match(LIST_ITEM)
        return false if item.nil?

        return indent - item[0].size <= MAX_LIST_INDENT
      end
      false
    end

    # Read the group starting at lines[i] and append its html to out.
    # Returns the index of the first line after the group.
    def render_group(lines, i, marker, out)
      indent = marker[:indent]
      tabs = []
      loop do
        content, i = tab_content(lines, i + 1, indent + 4)
        tabs << marker.merge(content: content)
        nxt = skip_blank(lines, i)
        marker = nxt < lines.size && tab_marker(lines, nxt)
        break unless marker && marker[:indent] == indent && !marker[:flags].include?('!')

        i = nxt
      end
      out.concat(group_html(tabs, ' ' * indent))
      i
    end

    # The lines indented by at least `indent` (and blank lines among
    # them) from lines[i], de-indented; and the index after them.
    def tab_content(lines, i, indent)
      content = []
      while i < lines.size
        line = lines[i]
        blank = line.strip.empty?
        break unless blank || line[/\A */].size >= indent

        content << (blank ? "\n" : line[indent..])
        i += 1
      end
      # trailing blank lines belong after the group
      while content.last == "\n"
        content.pop
        i -= 1
      end
      [content.join, i]
    end

    def skip_blank(lines, i)
      i += 1 while i < lines.size && lines[i].strip.empty?
      i
    end

    def group_html(tabs, pad)
      @groups += 1
      name = "#{@id_prefix}_#{@groups}"
      selected = tabs.index { |tab| tab[:flags].include?('+') } || 0
      p = prefix
      html = ["\n", %(<div class="#{p}" data-tabs="#{tabs.size}">\n)]
      tabs.each_index do |n|
        checked = n == selected ? ' checked="checked"' : ''
        html << %(<input type="radio" name="#{name}" id="#{name}_#{n + 1}"#{checked}>\n)
      end
      labels = tabs.each_with_index.map do |tab, n|
        %(<label for="#{name}_#{n + 1}">#{CGI.escapeHTML(tab[:label])}</label>)
      end
      html << %(<div class="#{p}-labels">#{labels.join}</div>\n)
      html << %(<div class="#{p}-content">\n)
      tabs.each do |tab|
        html << %(<div class="#{p}-block" markdown="1">\n)
        html << "\n"
        html.concat(transform(tab[:content]).lines)
        html << "\n" unless html.last.end_with?("\n")
        html << "\n"
        html << "</div>\n"
      end
      html << "</div>\n" << "</div>\n" << "\n"
      html.map { |line| line == "\n" ? line : "#{pad}#{line}" }
    end

    # Before the site's own styles, so they can override these
    def add_css(doc, count)
      head = doc.at('head')
      return if head.nil? || head.at("style[data-spaceship='tabs']")

      style = doc.create_element('style', css(count))
      style['data-spaceship'] = 'tabs'
      first = head.at('link[rel~="stylesheet"], style')
      first ? first.add_previous_sibling(style) : head.add_child(style)
    end

    # The rules showing the checked tab are per position, so they cover
    # the largest group on the page
    def css(count)
      p = prefix
      shown = (1..count).map do |n|
        input = ".#{p}>input:nth-child(#{n})"
        "#{input}:checked~.#{p}-content>.#{p}-block:nth-child(#{n}){display:block}" \
          "#{input}:checked~.#{p}-labels>label:nth-child(#{n})" \
          "{opacity:1;color:var(--#{p}-accent);border-color:var(--#{p}-accent)}" \
          "#{input}:focus-visible~.#{p}-labels>label:nth-child(#{n})" \
          "{outline:2px solid var(--#{p}-accent);outline-offset:-2px}"
      end
      ".#{p}{--#{p}-accent:#0969da;--#{p}-border:#d1d9e0;position:relative;margin:0 0 1rem}" \
        ".#{p}>input{position:absolute;opacity:0;width:1px;height:1px;margin:0;pointer-events:none}" \
        ".#{p}-labels{display:flex;overflow-x:auto;overflow-y:hidden;box-shadow:inset 0 -1px 0 var(--#{p}-border)}" \
        ".#{p}-labels>label{padding:.5rem 1rem;cursor:pointer;white-space:nowrap;" \
        "font-weight:500;opacity:.7;border-bottom:2px solid transparent}" \
        ".#{p}-labels>label:hover{opacity:1}" \
        ".#{p}-content{padding-top:.75rem}" \
        ".#{p}-block{display:none}" \
        ".#{p}-block>:first-child{margin-top:0}.#{p}-block>:last-child{margin-bottom:0}" \
        "#{shown.join}" \
        "@media (prefers-color-scheme:dark){.#{p}{--#{p}-accent:#4493f8;--#{p}-border:#3d444d}}"
    end
  end
end
