# frozen_string_literal: true

require 'set'

module Jekyll::Spaceship
  class TableProcessor < Processor
    # Table, row and per-handler state. A Struct with fixed members is much
    # cheaper than OpenStruct, which is created for every row.
    Scope = Struct.new(
      :table, :rows, :row, :cells, :cell, :reset, :scope,
      :colspan, :multi_row_cells, :multi_row_start,
      :span_row_cells, :col_index, :merge_cells, :removed
    )

    # Marks the tables written in Markdown, the only ones handled: an IAL
    # added after a table's last row in the markdown stage, removed again
    # in the html stage. Being in the HTML, it survives the build cache
    # and reaches the feed's html stage.
    TABLE_MARK = 'data-spaceship-table'
    TABLE_MARK_IAL = %({: #{TABLE_MARK}="1"})

    ATTR_LIST_PATTERN = /((?<!\\)\{:(?:([A-Za-z]\S*):)?(.*?)(?<!\\)\})/

    # Cell text that Markdown would render unchanged (wrapped in a <p>)
    PLAIN_CELL_PATTERN = /\A[\p{L}\p{N} ,;()%\/]+\z/
    CODE_TAG_PATTERN = /(\<code.*\>.*\<\/code\>)/

    def markdown_may_apply?(content)
      content.include?('|') || content.include?('{:')
    end

    def html_may_apply?(html)
      html.include?(TABLE_MARK)
    end

    def on_handle_markdown(content)
      content = handle_table_markdown(content) if content.include?('|')

      # pre-handle attribute list (AL)
      # definitions are applied to table cells in the html stage
      refs = page_state['attr_list_refs'] = {}
      content.scan(ATTR_LIST_PATTERN) do |result|
        ref = result[1]
        list = result[2]
        next if ref.nil?
        refs[ref] = refs.key?(ref) ? refs[ref] + list : list
      end
      content
    end

    # A line holding a pipe that isn't escaped, which Kramdown reads as a
    # table row; or text whose pipes are not cell separators and must stay
    # as written: code fenced with tildes and display math spanning lines.
    # Code spans, backtick fences and one-line math are already hidden by
    # pre_exclude. A <script type="text/markdown"> block is skipped too: it
    # is rendered on its own later, and its rows must be rewritten once.
    # All alternatives start at a line start, so a skipped block is
    # consumed whole.
    TABLE_ROW_PATTERN = %r{
      ^[ ]{0,3}<script\b[^>\n]*\btype=["']?text/markdown\b[^>\n]*>[\s\S]*?</script> |
      ^[ ]{0,3}(?<fence>~{3,})[^\n]*\n[\s\S]*?^[ ]{0,3}\k<fence>~*[ \t]*$ |
      ^[ ]{0,3}\$\$[\s\S]*?\$\$[ \t]*$ |
      (?<row>^[^\n]*(?<!\\)\|[^\n]*)
    }xi
    UNESCAPED_PIPE = /(?<!\\)\|/
    MATH_SPAN = /((?<!\\)\${1,2})[^\n]*?\1/
    # math and escaped colons, kept as they are, then an escaped backslash
    # or a backslash escaping a character the row escapes below
    MATH_OR_ESCAPE = /#{MATH_SPAN}|\\+:|\\\\|\\(?=[*$\[("_])/
    # the pipe closing a row whose last cell continues on the next line
    MULTILINE_ROW_END = /(?<!\\)(\|.*\\[^\S\n]*)\|[^\S\n]*\z/
    MARKDOWN_SPECIAL = /(?<!(?<!\\)\\)(\*|\$|\[(?!\^)|\(|\"|_)/
    # a link definition, not a footnote one ([^1]: text)
    REFERENCE_DEFINITION = /\n\s*(\[(?!\^)(.*)\]:\s*(\S+(\s+".*?")?))/

    # Rewrite each table row in one pass over the page; other lines are
    # left as they are.
    def handle_table_markdown(content)
      references = reference_rewrites(content)
      code_lines = indented_code_lines(content)
      content.gsub(TABLE_ROW_PATTERN) do
        match = Regexp.last_match
        next match[0] unless match[:row]
        next match[0] if code_lines&.include?(match.begin(0))
        # a block html tag starts an html block, not a row
        next match[0] if match[:row].match?(HTML_BLOCK_LINE)

        row = match[:row]
        newline = content[match.end(0)] == "\n"
        # a line starting with a tag can be html, which isn't marked
        mark = table_row?(row) && !row.match?(/\A[ \t>]*</) && !next_row?(content, match.end(0))
        row = handle_table_row(row, references, newline)
        row += "\n#{row[/\A[ \t>]*/]}#{TABLE_MARK_IAL}" if mark
        row
      end
    end

    # A row with a pipe outside math
    def table_row?(line)
      line.gsub(MATH_SPAN, '').match?(UNESCAPED_PIPE)
    end

    # Whether the line after pos (a line end) is a table row too
    def next_row?(content, pos)
      return false unless content[pos] == "\n"

      line_end = content.index("\n", pos + 1) || content.size
      table_row?(content[(pos + 1)...line_end])
    end

    INDENTED_LINE = /\A(?: {4}| {0,3}\t)/
    LIST_ITEM_LINE = /\A {0,3}(?:[*+-]|\d{1,9}[.)])(?:[ \t]|$)/

    # The offsets of the lines in indented code blocks: indented lines
    # after a blank line, unless they continue a list item
    def indented_code_lines(content)
      return nil unless content.match?(/^(?: {4}| {0,3}\t)/)

      lines = Set.new
      pos = 0
      blank = true
      in_list = false
      in_code = false
      content.each_line do |line|
        empty = line.strip.empty?
        indented = !empty && line.match?(INDENTED_LINE)
        in_code = false if in_code && !empty && !indented
        if in_code || (indented && blank && !in_list)
          in_code = true
          lines << pos
        elsif !empty && !indented
          if line.match?(LIST_ITEM_LINE)
            in_list = true
          elsif blank
            in_list = false
          end
        end
        blank = empty
        pos += line.size
      end
      lines
    end

    # Kramdown's block-level HTML elements, which it writes as text when
    # they are in a cell
    BLOCK_ELEMENTS = %w[address article aside blockquote caption details dd
                        div dl dt fieldset figcaption figure footer form h1 h2
                        h3 h4 h5 h6 header hgroup hr iframe li main nav ol p pre
                        section summary table tbody td tfoot th thead tr ul].freeze
    HTML_BLOCK_LINE = %r{\A {0,3}</?(?:#{BLOCK_ELEMENTS.join('|')})\b}i
    TAG_ATTRIBUTES = %q{(?:[^>"']|"[^"]*"|'[^']*')*>}
    BLOCK_TAG = %r{(?<!\\)</?(?:#{BLOCK_ELEMENTS.join('|')})\b#{TAG_ATTRIBUTES}}i
    # a tag, or an autolink
    HTML_TAG = %r{(?<!\\)</?[A-Za-z][\w-]*\b#{TAG_ATTRIBUTES}}
    # math written \(...\), and as the mathjax processor escapes it
    PAREN_MATH = /(?<!\\)\\{1,2}\(.*?\\{1,2}\)/
    KEPT_MARK = /\u0000(\d+)\u0000/

    # Raw block html in a cell stays html: kramdown keeps it as it is
    # when it is in a nomarkdown extension
    def keep_block_html(content)
      content.gsub(BLOCK_TAG) { |tag| "{::nomarkdown}#{tag}{:/}" }
    end

    def handle_table_row(row, references, newline)
      # inline reference-style links: the html stage renders cells alone
      references.each { |pattern, replace| row = row.gsub(pattern, replace) }

      # pre-handle row-span
      row = row.sub(MULTILINE_ROW_END, '\1') if newline

      # escape | and :
      row = row.gsub(/\|(?=\|)/, '\\|')
        .gsub(/\\:(?=[^\n]*?(?<!\\)\|)/, '\\\\\\\\:')
        .gsub(/((?<!\\)\|[^\n]*?)(\\:)/, '\1\\\\\\\\:')

      # escape * and _ and $ etc., unless the row's pipes are all in math
      return row unless table_row?(row)

      # set aside from the escaping below: \(...\) math, left to MathJax,
      # and raw html tags; block ones are kept html in a nomarkdown
      # extension (in a row starting with a pipe only: other lines can be
      # in an html block)
      kept = []
      keep = ->(text) { "\u0000#{kept.push(text).size - 1}\u0000" }
      row = row.gsub(PAREN_MATH) { |math| keep.call(math) } if row.include?('\\(')
      if row.include?('<')
        block = row.match?(/\A[ \t>]*\|/)
        row = row.gsub(HTML_TAG) do |tag|
          keep.call(block ? keep_block_html(tag) : tag)
        end
      end

      # cells are rendered twice, by kramdown and again on their own, so a
      # backslash escaping a character outside math gets one more, to stay
      # an escape in the second rendering: \* stays a *, \\ a \
      row = row.gsub(MATH_OR_ESCAPE) { |m| m.start_with?('$') || m.end_with?(':') ? m : m * 2 }
      row = row.gsub(MARKDOWN_SPECIAL, '\\\\\1')
      return row if kept.empty?

      row.gsub(KEPT_MARK) { kept[Regexp.last_match(1).to_i] }
    end

    # [pattern, replacement] pairs turning the page's reference-style links
    # into inline links
    def reference_rewrites(content)
      references = {}
      content.scan(REFERENCE_DEFINITION) do |match_data|
        references[match_data[1]] = match_data[2]
      end
      full = references.map do |key, val|
        [/\[([^\n\]]*?)\]\s*\[#{Regexp.escape(key)}\]/, "[\\1](#{val})"]
      end
      shortcut = references.map do |key, val|
        [/\[#{Regexp.escape(key)}\](?!\s*\(.*?\))/, "[#{key}](#{val})"]
      end
      full + shortcut
    end

    def on_handle_html_document(doc)
      data = self.table_scope_data
      @markdown_converter = self.converter('markdown')
      @warnings = {}

      doc.xpath("descendant-or-self::*[@#{TABLE_MARK}] | descendant-or-self::text()[contains(., '#{TABLE_MARK}')]").each do |node|
        if node.text?
          # a mark kramdown did not read as an IAL, e.g. in an html block
          node.content = node.content.gsub(/\n?[ \t>]*#{Regexp.escape(TABLE_MARK_IAL)}/, '')
        else
          node.remove_attribute(TABLE_MARK)
          handle_table(node, data) if node.name == 'table'
        end
        self.handled = true
      end
      log_warnings
    end

    def handle_table(table, data)
      return if table.ancestors.any? { |node| node.name == 'code' || node.name == 'pre' }

      # the table's own rows, not those of a table in a cell
      rows = table.xpath('./tr | ./*/tr')
      data.table = table
      data.rows = rows
      data.reset.call :table
      rows.each do |row|
        cells = row_cells(row)
        data.row = row
        data.cells = cells
        data.reset.call :row
        cells.each do |cell|
          data.cell = cell
          handle_colspan(data)
          handle_multi_rows(data)
          handle_text_align(data)
          handle_rowspan(data)
        end
      end
      # rows merged into a multiline row were removed
      rows = rows.select(&:parent)
      rows = remove_empty_rows(rows)
      rows.each do |row|
        row_cells(row).each do |cell|
          data.cell = cell
          handle_format(data)
          handle_attr_list(data)
          handle_scope(cell)
        end
      end
    end

    def warn_once(kind, detail = nil)
      (@warnings[kind] ||= Set.new) << detail
    end

    WARNINGS = {
      :colspan => 'a colspan (||) would drop the content of the cells after it, so they are kept',
      :event_attribute => 'event handler attributes are not set on table cells, dropped:'
    }.freeze

    def log_warnings
      @warnings.each do |kind, details|
        details = details.compact.to_a
        message = "#{page_name}: #{WARNINGS[kind]}"
        message += " #{details.join(', ')}" unless details.empty?
        logger.warn message
      end
    end

    def page_name
      page = self.page
      %i(relative_path path).each do |name|
        return page.public_send(name).to_s if page.respond_to?(name) && page.public_send(name)
      end
      'a page'
    end

    # Rows whose cells were all merged into the cells above (^^) are
    # removed: a row without cells is invalid. The cells spanning them
    # span one row less.
    def remove_empty_rows(rows)
      covering = []
      index = 0
      parent = nil
      rows.reject do |row|
        if row.parent != parent
          parent = row.parent
          covering = []
          index = 0
        end
        cells = row_cells(row)
        if cells.empty?
          covering.each do |cell, start|
            span = cell['rowspan'].to_i
            next unless start + span > index
            span > 2 ? cell['rowspan'] = (span - 1).to_s : cell.remove_attribute('rowspan')
          end
          row.remove
          next true
        end
        cells.each { |cell| covering << [cell, index] if cell['rowspan'].to_i > 1 }
        index += 1
        false
      end
    end

    # Header cells say what they are the header of
    def handle_scope(cell)
      return unless cell.name == 'th' && cell['scope'].nil?

      if cell.parent&.parent&.name == 'thead'
        cell['scope'] = cell['colspan'].to_i > 1 ? 'colgroup' : 'col'
      else
        cell['scope'] = 'row'
      end
    end

    def row_cells(row)
      row.element_children.select { |node| node.name == 'td' || node.name == 'th' }
    end

    # A cell's HTML. Serializing is costly, and a cell holding only text
    # without characters HTML escapes serializes to that text.
    def cell_html(cell)
      children = cell.children
      return '' if children.empty?

      if children.size == 1 && children.first.text?
        text = children.first.content
        return text unless text.match?(/[&<>\u00A0]/)
      end
      cell.inner_html
    end

    def table_scope_data
      data = Scope.new
      namespaces = {}
      data.reset = ->(scope, namespace = nil) {
        namespaces.each do |key, val|
          if namespace == key or namespace.nil?
            val[scope] = Scope.new
          end
        end
      }
      data.scope = ->(namespace) {
        namespaces[namespace] ||= Scope.new.tap do |s|
          s.table = Scope.new
          s.row = Scope.new
        end
      }
      data
    end

    def handle_colspan(data)
      scope = data.scope.call __method__
      cells = data.cells
      cell = data.cell

      if scope.table.row != data.row
        scope.table.row = data.row
        scope.row.colspan = 0
        scope.row.removed = []
      end

      # the cells a colspan takes the place of: the row's last ones, when
      # they are empty (kramdown adds empty cells to short rows)
      if cell == cells.last and scope.row.colspan > 0
        cells.count.downto(cells.count - scope.row.colspan + 1) do |i|
          c = cells[i - 1]
          break unless c.get_attribute('colspan').nil?
          unless blank_cell?(c)
            warn_once :colspan
            break
          end
          c.remove
          scope.row.removed << c
        end
      end

      span_columns(cell, scope)
      limit_colspan(cells, scope.row.removed) if cell == cells.last
    end

    # A cell without content (kramdown fills the cells it adds with a
    # no-break space)
    def blank_cell?(cell)
      cell.element_children.empty? && cell.content.match?(/\A[[:space:]]*\z/)
    end

    def span_columns(cell, scope)
      return unless cell.content.include?('|')
      html = cell_html(cell)
      result = html.match(/(\|)+$/)
      return if result.nil?

      cell.inner_html = html.gsub(/(\|)+$/, '')
      colspan = result[0].count('|')
      scope.row.colspan += colspan
      cell.set_attribute('colspan', colspan + 1)
    end

    # A row spans as many columns as kramdown gave it cells, the table's
    # column count: colspans are cut down to fit
    def limit_colspan(cells, removed)
      kept = cells - removed
      excess = kept.sum { |c| [c['colspan'].to_i, 1].max } - cells.count
      kept.reverse_each do |c|
        break if excess <= 0
        span = c['colspan'].to_i
        next if span < 2

        span -= (cut = [excess, span - 1].min)
        excess -= cut
        span > 1 ? c['colspan'] = span.to_s : c.remove_attribute('colspan')
      end
    end

    def handle_multi_rows(data)
      scope = data.scope.call __method__
      cells = data.cells
      row = data.row
      cell = data.cell

      if scope.table.table != data.table
        scope.table.table = data.table
        scope.table.multi_row_cells = nil
        scope.table.multi_row_start = false
      end

      # the cells a row continuing a multiline row is merged into
      if cell == cells.first
        continued = scope.table.multi_row_start && scope.table.multi_row_cells != cells
        data.merge_cells = continued ? scope.table.multi_row_cells : nil
      end

      # handle multi-rows
      return if cell != cells.last

      match = cell.content.match(/(?<!\\)\\\s*$/)
      if match
        edit_text(cell, :last) { |text| text.sub(/(?<!\\)\\\s*\z/, '') }
        if not scope.table.multi_row_start
          scope.table.multi_row_cells = cells
          scope.table.multi_row_start = true
        end
      end

      if scope.table.multi_row_cells != cells and scope.table.multi_row_start
        for i in 0...scope.table.multi_row_cells.count do
          multi_row_cell = scope.table.multi_row_cells[i]
          append_cell_line(multi_row_cell, cell_html(cells[i]))
        end
        row.remove
      end
      scope.table.multi_row_start = false if not match
    end

    def handle_rowspan(data)
      scope = data.scope.call __method__
      cell = data.cell
      cells = data.cells

      if scope.table.table != data.table
        scope.table.table = data.table
        scope.table.span_row_cells = []
      end
      if scope.row.row != data.row
        scope.row.row = data.row
        scope.row.col_index = 0
      end

      # a row continuing a multiline row is merged into that row's cells,
      # which the next rows' ^^ cells merge into
      merge_cells = data.merge_cells
      span_cell = scope.table.span_row_cells[scope.row.col_index]
      if merge_cells.nil? and span_cell and cell.content.include?('^^') and
          (html = cell_html(cell)).match(/^\s*\^{2}/)
        # the cell is removed below: only its remaining content is used
        html = html.gsub(/^\s*\^{2}/, '')
        # an empty merged cell only extends the rowspan
        unless html.strip.empty?
          if blank_cell?(span_cell)
            span_cell.inner_html = html
          else
            append_cell_line(span_cell, html)
          end
        end
        rowspan = span_cell.get_attribute('rowspan') || 1
        rowspan = rowspan.to_i + 1
        span_cell.set_attribute('rowspan', "#{rowspan}")
        cell.remove
      else
        target = merge_cells ? merge_cells[cells.index(cell)] : cell
        scope.table.span_row_cells[scope.row.col_index] = target || cell
      end
      scope.row.col_index += [cell.get_attribute('colspan').to_i, 1].max
    end

    # Change the first or last text of a cell that isn't blank, leaving
    # the html around it
    def edit_text(cell, which)
      nodes = cell.xpath('.//text()')
      nodes = nodes.reverse if which == :last
      node = nodes.find { |n| !n.content.strip.empty? }
      return false if node.nil?

      text = yield node.content
      return false if text.nil? || text == node.content

      node.content = text
      true
    end

    # An alignment marker is a colon apart from the text: ": text" aligns
    # left, "text :" right, ": text :" centers; ":smile:" or "10:" are text
    def handle_text_align(data)
      cell = data.cell

      # pre-handle text align: both markers are colons
      return unless cell.content.include?(':')

      align = 0
      align += 1 if edit_text(cell, :first) { |text| text.sub(/\A(\s*):(?=\s|\z)/, '\1') }
      align += 2 if edit_text(cell, :last) { |text| text.sub(/(?<=\s|\A):(\s*)\z/, '\1') }

      # handle text align
      return if align == 0

      # handle escape colon
      cell.xpath('.//text()').each do |node|
        node.content = node.content.gsub(/\\:/, ':') if node.content.include?('\\:')
      end

      style = cell.get_attribute('style')
      if align == 1
        align = 'text-align: left'
      elsif align == 2
        align = 'text-align: right'
      elsif align == 3
        align = 'text-align: center'
      end

      # handle existed inline-style
      if style&.match(/text-align:.+/)
        style = style.gsub(/text-align:.+/, align)
      else
        style = align
      end
      cell.set_attribute('style', style)
    end

    # Examples:
    # {:ref-name: .cls1 title="hello" }
    # {: #id ref-name data="world" }
    # {: #id title="hello" }
    # {: .cls style="color: #333" }
    def handle_attr_list(data)
      cell = data.cell
      return unless cell.content.include?('{:')
      content = cell_html(cell)
      refs = page_state['attr_list_refs'] || {}
      # inline attribute list(IAL) handler
      ial_handler = ->(list) do
        list.scan(/(\S+)=(”|"|')(.*?)\2|(\S+)/) do |attr|
          key = attr[0]
          val = attr[2]
          single = attr[3]
          if !key.nil?
            # no script from an attribute list: on* attributes are dropped
            next warn_once(:event_attribute, key.downcase) if key.match?(/\Aon/i)

            val = (cell.get_attribute(key) || '') + val
            cell.set_attribute(key, val)
          elsif !single.nil?
            if single.start_with? '#'
              key = 'id'
              val = single[1..-1]
            elsif single.start_with? '.'
              key = 'class'
              val = cell.get_attribute(key) || ''
              val += (val.size.zero? ? '' : ' ') + single[1..-1]
            elsif refs.key? single
              ial_handler.call refs[single]
            end
            unless key.nil?
              cell.set_attribute(key, val)
            end
          end
        end
      end
      # handle attribute list
      content.scan(ATTR_LIST_PATTERN) do |result|
        ref = result[1]
        list = result[2]
        # handle inline attribute list
        ial_handler.call list if ref.nil?
        # remove attr_list
        content = content.sub(result[0], '')
      end
      cell.inner_html = content
    end

    # Turn a cell's HTML back into Markdown source for re-rendering.
    # Escaped html (&lt;) stays escaped, as kramdown wrote it; elements
    # stay elements, block ones too.
    def prepare_cell_markdown(content)
      content = content.gsub(/(?<!\\)\|/, '\\|') if content.include?('|')
      content = content.gsub(/^\s+|\s+$/, '')
      content = keep_block_html(content) if content.include?('<')
      content
    end

    # Inline math, which is set aside while a cell is rendered, as the
    # mathjax processor keeps it in paragraphs
    CELL_MATH = /(?<!\\)\$[^\n$]+?(?<!\\)\$|(?<!\\)\\\(.*?\\\)/

    def render_cell_markdown(content)
      math = []
      if content.include?('$') || content.include?('\\(')
        content = content.gsub(CELL_MATH) do |expr|
          "SPACESHIPMATH#{object_id}X#{math.push(expr).size - 1}X"
        end
      end
      html = @markdown_converter.convert(content)
      return html if math.empty?

      html.gsub(/SPACESHIPMATH#{object_id}X(\d+)X/) { math[Regexp.last_match(1).to_i] }
    end

    # A list, heading or quote marker starting a one-line cell; kramdown
    # renders cells inline, so the marker is text
    BLOCK_MARKER = /\A(\s*)(?:([*+-]|#+|>)|(\d+)([.)]))(?=\s)/

    def escape_block_marker(content)
      return content if content.include?("\n")

      content.sub(BLOCK_MARKER) { "#{$1}#{$2 ? "\\#{$2}" : "#{$3}\\#{$4}"}" }
    end

    def handle_format(data)
      cell = data.cell
      cvter = @markdown_converter
      return if cvter.nil?
      # a nested table is html written in the cell, which markdown would
      # mangle; it is handled as a table of its own
      return if cell.at_css('table')

      original = cell_html(cell)
      if original.include?('<code')
        content = self.pre_exclude(original, [CODE_TAG_PATTERN])
        content = self.post_exclude(prepare_cell_markdown(content))
      else
        content = prepare_cell_markdown(original)
      end
      content = escape_block_marker(content)
      # skip the Markdown and HTML round trip when it can't change anything
      if content =~ PLAIN_CELL_PATTERN
        cell.content = content unless original == content
        return
      end
      html = render_cell_markdown(content)
      # a single paragraph: keep its content, not the <p>, which could hold
      # block html the html parser would move out of it
      paragraph = html.match(%r{\A\s*<p>(.*)</p>\s*\z}m)
      if paragraph && !paragraph[1].include?('<p')
        cell.children.each(&:unlink)
        cell.add_child(Html.fragment_for(cell, paragraph[1]))
        return
      end
      fragment = Html.fragment_for(cell, html)
      nodes = fragment.children
      # a single paragraph: keep its content, not the <p>
      nodes = nodes.flat_map { |node| node.children.to_a } if nodes.first&.name == 'p'
      # move the parsed nodes in, rather than serializing and parsing again
      cell.children.each(&:unlink)
      nodes.each { |node| cell.add_child(node) }
    end

    # Append "<br>" and html to a cell, parsing only the new part
    def append_cell_line(cell, html)
      cell.add_child(Html.fragment_for(cell, "\n<br>\n#{html}"))
    end
  end
end
