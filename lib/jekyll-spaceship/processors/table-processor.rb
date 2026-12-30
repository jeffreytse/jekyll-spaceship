# frozen_string_literal: true

module Jekyll::Spaceship
  class TableProcessor < Processor
    # Table, row and per-handler state. A Struct with fixed members is much
    # cheaper than OpenStruct, which is created for every row.
    Scope = Struct.new(
      :table, :rows, :row, :cells, :cell, :reset, :scope,
      :colspan, :multi_row_cells, :multi_row_start,
      :span_row_cells, :col_index
    )

    ATTR_LIST_PATTERN = /((?<!\\)\{:(?:([A-Za-z]\S*):)?(.*?)(?<!\\)\})/

    # Cell text that Markdown would render unchanged (wrapped in a <p>)
    PLAIN_CELL_PATTERN = /\A[\p{L}\p{N} ,;()%\/]+\z/
    CODE_TAG_PATTERN = /(\<code.*\>.*\<\/code\>)/

    def markdown_may_apply?(content)
      content.include?('|') || content.include?('{:')
    end

    def html_may_apply?(html)
      html.match?(/<table/i)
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
      content.gsub(TABLE_ROW_PATTERN) do
        match = Regexp.last_match
        next match[0] unless match[:row]

        handle_table_row(match[:row], references, content[match.end(0)] == "\n")
      end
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
      return row unless row.gsub(MATH_SPAN, '').match?(UNESCAPED_PIPE)

      # cells are rendered twice, by kramdown and again on their own, so a
      # backslash escaping a character outside math gets one more, to stay
      # an escape in the second rendering: \* stays a *, \\ a \
      row = row.gsub(MATH_OR_ESCAPE) { |m| m.start_with?('$') || m.end_with?(':') ? m : m * 2 }
      row.gsub(MARKDOWN_SPECIAL, '\\\\\1')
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

      # handle each table
      doc.css('table').each do |table|
        next if table.ancestors.any? { |node| node.name == 'code' || node.name == 'pre' }
        rows = table.css('tr')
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
        rows.each do |row|
          # rows merged into a multiline row were removed
          next if row.parent.nil?

          row_cells(row).each do |cell|
            data.cell = cell
            handle_format(data)
            handle_attr_list(data)
          end
        end
        self.handled = true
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
      end

      # handle colspan
      if cell == cells.last and scope.row.colspan > 0
        cells.count.downto(cells.count - scope.row.colspan + 1) do |i|
          c = cells[i - 1]
          return unless c.get_attribute('colspan').nil?
          c.remove
        end
      end

      return unless cell.content.include?('|')
      html = cell_html(cell)
      result = html.match(/(\|)+$/)
      return if result.nil?

      cell.inner_html = html.gsub(/(\|)+$/, '')
      result = result[0]
      colspan = result.scan(/\|/).count
      scope.row.colspan += colspan
      cell.set_attribute('colspan', colspan + 1)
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

      # handle multi-rows
      return if cell != cells.last

      match = cell.content.match(/(?<!\\)\\\s*$/)
      if match
        cell.content = cell.content.gsub(/(?<!\\)\\\s*$/, '')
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

      # handle rowspan
      span_cell = scope.table.span_row_cells[scope.row.col_index]
      if span_cell and cell.content.include?('^^') and
          (html = cell_html(cell)).match(/^\s*\^{2}/)
        # the cell is removed below: only its remaining content is used
        html = html.gsub(/^\s*\^{2}/, '')
        # an empty merged cell only extends the rowspan
        append_cell_line(span_cell, html) unless html.strip.empty?
        rowspan = span_cell.get_attribute('rowspan') || 1
        rowspan = rowspan.to_i + 1
        span_cell.set_attribute('rowspan', "#{rowspan}")
        cell.remove
      else
        scope.table.span_row_cells[scope.row.col_index] = cell
      end
      scope.row.col_index += [cell.get_attribute('colspan').to_i, 1].max
    end

    def handle_text_align(data)
      cell = data.cell

      # pre-handle text align: both markers are colons
      text = cell.content
      return unless text.include?(':')

      align = 0
      if text.match(/^\s*:(?!:)/)
        cell.content = cell.content.gsub(/^\s*:/, '')
        align += 1
      end
      if cell.content.match(/(?<!\\):\s*$/)
        cell.content = cell.content.gsub(/:\s*$/, '')
        align += 2
      end

      # handle text align
      return if align == 0

      # handle escape colon
      cell.content = cell.content.gsub(/\\:/, ':')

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

    # Turn a cell's HTML back into Markdown source for re-rendering
    def prepare_cell_markdown(content)
      content = content.gsub(/(?<!\\)\|/, '\\|') if content.include?('|')
      content = content.gsub(/^\s+|\s+$/, '')
      if content.include?('&')
        content = content.gsub(/&lt;/, '<').gsub(/&gt;/, '>')
      end
      content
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
      fragment = Html.fragment_for(cell, cvter.convert(content))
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
