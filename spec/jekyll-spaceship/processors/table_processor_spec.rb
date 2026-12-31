# frozen_string_literal: true

RSpec.describe Jekyll::Spaceship::TableProcessor do
  MARKDOWN_SITE = Struct.new(:converters).new(
    [Jekyll::Converters::Markdown.new(Jekyll.configuration('quiet' => true))]
  )

  # Cell markdown is rendered with the page's markdown converter, so the
  # processor needs a page that exposes the site converters.
  subject(:processor) do
    described_class.new.tap do |p|
      p.instance_variable_set(:@page, Struct.new(:site).new(MARKDOWN_SITE))
    end
  end

  def table(markdown)
    render_markdown(processor, markdown).at('table')
  end

  def body_rows(markdown)
    table(markdown).css('tbody tr')
  end

  def squish(node)
    node.text.gsub(/[[:space:]]+/, ' ').strip
  end

  def cell_texts(row)
    row.css('td').map { |td| td.text.strip }
  end

  describe 'colspan' do
    it 'merges a cell with the next one for each extra pipe' do
      row = body_rows("| a | b |\n|---|---|\n| 1 ||\n").first
      expect(row.css('td').map { |td| td['colspan'] }).to eq(['2'])
    end

    it 'spans three columns with three pipes' do
      row = body_rows("| a | b | c |\n|---|---|---|\n| x |||\n").first
      expect(row.css('td').map { |td| [td.text.strip, td['colspan']] }).to eq([['x', '3']])
    end

    it 'leaves regular cells without colspan' do
      row = body_rows("| a | b |\n|---|---|\n| 1 | 2 |\n").first
      expect(row.css('td').map { |td| td['colspan'] }).to eq([nil, nil])
    end

    it 'treats escaped pipes as text' do
      header = table("| : Fruits \\|\\| Food : |||\n|---|---|---|\n| a | b | c |\n").at('th')
      expect(header.text.strip).to eq('Fruits || Food')
    end
  end

  describe 'rowspan' do
    let(:markdown) { "| a | b |\n|---|---|\n| x | 1 |\n| ^^ | 2 |\n" }

    it 'merges a ^^ cell into the cell above' do
      expect(body_rows(markdown).first.at('td')['rowspan']).to eq('2')
    end

    it 'removes the merged cell from its row' do
      expect(cell_texts(body_rows(markdown).last)).to eq(['2'])
    end

    it 'keeps counting for consecutive ^^ cells' do
      rows = body_rows("| a | b |\n|---|---|\n| x | 1 |\n| ^^ | 2 |\n| ^^ | 3 |\n")
      expect(rows.first.at('td')['rowspan']).to eq('3')
    end

    it 'appends the content of the ^^ cell on a new line' do
      rows = body_rows("| a | b |\n|---|---|\n| x | 1 |\n| ^^ y | 2 |\n")
      expect(rows.first.at('td').inner_html).to match(/x\s*<br>\s*y/)
    end

    it 'does not append an empty line break for an empty ^^ cell' do
      expect(body_rows(markdown).first.at('td').inner_html.strip).to eq('x')
    end
  end

  describe 'multiline' do
    let(:markdown) { "| a | b |\n|---|---|\n| x | 1 \\\n| y | 2 |\n| z | 3 |\n" }

    it 'joins rows ending with a backslash into one row' do
      expect(body_rows(markdown).size).to eq(2)
    end

    it 'joins the cell contents with line breaks' do
      contents = body_rows(markdown).first.css('td').map { |td| td.inner_html.gsub(/\s+/, '') }
      expect(contents).to eq(['x<br>y', '1<br>2'])
    end

    it 'keeps rows after the multiline block' do
      expect(cell_texts(body_rows(markdown).last)).to eq(%w(z 3))
    end
  end

  describe 'cell alignment' do
    def aligned(cell)
      table("| h |\n|---|\n| #{cell} |\n").at('td')
    end

    it 'centers a cell wrapped in colons' do
      expect(aligned(': c :')['style']).to eq('text-align: center')
    end

    it 'right-aligns a cell ending with a colon' do
      expect(aligned('c :')['style']).to eq('text-align: right')
    end

    it 'left-aligns a cell starting with a colon' do
      expect(aligned(': c')['style']).to eq('text-align: left')
    end

    it 'leaves a cell without colons unaligned' do
      expect(aligned('c')['style']).to be_nil
    end

    it 'removes the alignment colons from the content' do
      expect(aligned(': c :').text.strip).to eq('c')
    end

    it 'leaves cells without colons unaligned' do
      expect(aligned('c')['style']).to be_nil
    end

    it 'applies column alignment from the delimiter row' do
      th = table("| h |\n|:--|\n| c |\n").at('th')
      expect(th['style']).to eq('text-align: left')
    end
  end

  describe 'cell markdown' do
    it 'renders inline markdown inside cells' do
      cell = table("| h |\n|---|\n| **b** _i_ |\n").at('td')
      expect(cell.inner_html).to eq('<strong>b</strong> <em>i</em>')
    end

    it 'resolves reference-style links inside cells' do
      cell = table("| h |\n|---|\n| [l][r] |\n\n[r]: https://x.com \"T\"\n").at('td a')
      expect([cell['href'], cell['title'], cell.text]).to eq(['https://x.com', 'T', 'l'])
    end

    # #88: a footnote definition was read as a link reference, so the
    # footnote marker was followed by its text, e.g. "1(Test)"
    it 'keeps footnotes inside cells as footnotes' do
      html = table("| h | h |\n| - | - |\n| a | b[^1] and [^note] |\n\n[^1]: First\n[^note]: Second note\n")
      cell = html.css('td').last
      expect(cell.css('sup a').map { |a| a['href'] }).to eq(['#fn:1', '#fn:note'])
      expect(cell.text).to eq('b1 and 2')
    end

    it 'still resolves link references next to footnotes' do
      cell = table("| h |\n|---|\n| [l][r][^1] |\n\n[r]: https://x.com\n[^1]: Note\n").at('td')
      expect(cell.at('a')['href']).to eq('https://x.com')
      expect(cell.at('sup a')['href']).to eq('#fn:1')
    end

    it 'keeps inline code inside cells literal' do
      cell = table("| h |\n|---|\n| `a < b *x*` and *y* |\n").at('td')
      expect([cell.at('code').text, cell.at('em').text]).to eq(['a < b *x*', 'y'])
      expect(cell.at('code em')).to be_nil
    end

    it 'keeps escaped angle brackets as text' do
      expect(table("| h |\n|---|\n| a &lt; b |\n").at('td').text).to eq('a < b')
    end

    it 'does not wrap single paragraph cells in <p>' do
      expect(table("| h |\n|---|\n| text |\n").at('td p')).to be_nil
    end
  end

  describe 'inline attribute lists' do
    let(:cell) { table("| h |\n|---|\n| c {: .cls #id style=\"color: red\"} |\n").at('td') }

    it 'adds classes' do
      expect(cell['class']).to eq('cls')
    end

    it 'adds the id' do
      expect(cell['id']).to eq('id')
    end

    it 'adds key-value attributes' do
      expect(cell['style']).to eq('color: red')
    end

    it 'removes the attribute list from the content' do
      expect(cell.text.strip).to eq('c')
    end

    it 'applies attributes from named definitions, merging repeated ones' do
      markdown = "{:ref: .r1}\n{:ref: .r2}\n\n| h |\n|---|\n| c {: ref} |\n"
      expect(table(markdown).at('td')['class']).to eq('r1 r2')
    end

    it 'keeps named definitions to the page that defines them' do
      process_markdown(processor, "{:ref: .r1}\n")
      # another page, e.g. an .html page, which has no markdown stage
      other = Struct.new(:site).new(MARKDOWN_SITE)
      processor.instance_variable_set(:@page, other)
      html = markdown_to_html("| h |\n|---|\n| c {: ref} |\n")
      expect(process_html(processor, html).at('td')['class']).to be_nil
    end
  end

  describe 'README rowspan and colspan example' do
    let(:rows) do
      body_rows(<<~MARKDOWN)
        |              Stage | Direct Products | ATP Yields |
        | -----------------: | --------------: | ---------: |
        |         Glycolysis |          2 ATP              ||
        | ^^                 |          2 NADH |   3--5 ATP |
        | Pyruvaye oxidation |          2 NADH |      5 ATP |
        |  Citric acid cycle |          2 ATP              ||
        | ^^                 |          6 NADH |     15 ATP |
        | ^^                 |         2 FADH2 |      3 ATP |
        |                               30--32 ATP        |||
      MARKDOWN
    end

    it 'produces the documented rowspans' do
      expect(rows.css('td[rowspan]').map { |td| td['rowspan'] }).to eq(%w(2 3))
    end

    it 'produces the documented colspans' do
      expect(rows.css('td[colspan]').map { |td| td['colspan'] }).to eq(%w(2 2 3))
    end

    it 'keeps one row per markdown row' do
      expect(rows.size).to eq(7)
    end
  end

  describe 'markdown stage' do
    let(:mark) { '{: data-spaceship-table="1"}' }

    it 'escapes emphasis markers in table rows so cells are formatted later' do
      expect(processor.on_handle_markdown("| *a* |\n")).to eq("| \\*a\\* |\n#{mark}\n")
    end

    it 'leaves lines outside tables alone' do
      expect(processor.on_handle_markdown("*a* text\n")).to eq("*a* text\n")
    end

    it 'inlines reference-style links used in table rows' do
      markdown = "| [l][r] |\n\n[r]: https://x.com\n"
      row = processor.on_handle_markdown(markdown).lines.first
      expect(row).to match(%r{\\?\[l\]\\?\(https://x\.com\)})
    end
  end

  describe 'handled flag' do
    it 'is set when a table was processed' do
      table("| a |\n|---|\n| 1 |\n")
      expect(processor.handled).to be true
    end

    it 'is not set for pages without tables' do
      render_markdown(processor, "just text\n")
      expect(processor.handled).to be_falsey
    end
  end

  it 'leaves tables inside code blocks untouched' do
    source = "| a | b |\n|---|---|\n| 1 ||\n"
    doc = render_markdown(processor, "```\n#{source}```\n")
    expect(doc.at('pre').text).to eq(source)
  end

  describe 'finding table rows' do
    let(:mark) { '{: data-spaceship-table="1"}' }

    it 'escapes every row, even one that starts with the text of another' do
      out = process_markdown(processor, "| a *b* |\n| a *b* | *c* |\n")
      expect(out.lines.last).not_to match(/(?<!\\)\*c/)
    end

    it 'leaves rows in tilde fenced code alone' do
      doc = render_markdown(processor, "~~~\na | *b* ||\n~~~\n")
      expect(doc.at('pre').text).to eq("a | *b* ||\n")
    end

    it 'leaves pipes in display math spanning lines alone' do
      markdown = "$$\n|x| = y_1\n$$\n"
      expect(process_markdown(processor, markdown)).to eq(markdown)
    end

    it 'keeps an escaped colon literal whether or not the row has markdown' do
      rows = body_rows("| a | b |\n|---|---|\n| \\:x | y |\n| \\:x | *y* |\n")
      expect(rows.map { |row| row.at('td').text.strip }).to eq([':x', ':x'])
    end

    it 'keeps the closing pipe of a last row with no line after it' do
      expect(process_markdown(processor, "| a \\ |")).to eq("| a \\ |\n#{mark}")
    end

    it 'leaves a line whose pipes are all inside math alone' do
      expect(processor.on_handle_markdown("$a|b_1$\n")).to eq("$a|b_1$\n")
    end

    it 'keeps the blank line after a multiline row' do
      expect(process_markdown(processor, "| a \\ |\n\nText\n")).to eq("| a \\ \n#{mark}\n\nText\n")
    end
  end

  describe 'edge cases' do
    it 'leaves an html table written inside <pre> alone' do
      doc = process_html(processor, '<pre><table><tr><td>: a :</td></tr></table></pre>')
      cell = doc.at('td')
      expect([cell.text, cell['style']]).to eq([': a :', nil])
    end

    it 'keeps a literal pipe inside a cell without spanning columns' do
      cell = table("| h |\n|---|\n| a \\| b |\n").at('td')
      expect([cell.text.strip, cell['colspan']]).to eq(['a | b', nil])
    end

    it 'applies a definition written in a cell to cells referencing it, not to its own cell' do
      cells = body_rows("| h |\n|---|\n| c {:ref: .x} |\n| d {: ref} |\n").map { |row| row.at('td') }
      expect(cells.map { |c| [c.text.strip, c['class']] }).to eq([['c', nil], ['d', 'x']])
    end
  end

  # #93: escaped quotes and a link in the same table broke its rows
  describe 'escaped quotes with links' do
    markdown = <<~MD
      | Id | Col 1 | Col 2 | Col 3 |
      |----------
      | 1 | Won\\'t | Must | Can\\'t |
      | [2](/test) | Can\\'t | Won\\'t | Must |
      | 3 | Must | Won\\'t | Can\\'t |
    MD

    it 'keeps every row and cell' do
      rows = table(markdown).css('tbody tr').map { |row| row.css('td').map { |td| td.text.strip } }
      expect(rows).to eq([%w(1 Won’t Must Can’t), %w(2 Can’t Won’t Must), %w(3 Must Won’t Can’t)])
    end

    it 'keeps the link' do
      expect(table(markdown).at('tbody a')['href']).to eq('/test')
    end
  end

  # #41: cells are rendered as Kramdown renders them, inline
  describe 'block markers and escapes in cells' do
    def last_cells(markdown)
      table(markdown).css('tbody tr').map { |row| row.css('td').last.inner_html.strip }
    end

    it 'keeps list, heading and quote markers in a cell as text' do
      cells = last_cells("| h | h |\n|---|---|\n| a | * item |\n| b | - item |\n| c | 1. item |\n| d | # title |\n| e | > quote |\n")
      expect(cells).to eq(['* item', '- item', '1. item', '# title', '&gt; quote'])
    end

    it 'keeps escaped characters as Kramdown does' do
      cells = last_cells("| h | h |\n|---|---|\n| a | \\* item |\n| b | \\\\* item |\n| c | \\_x\\_ and \\\\ |\n")
      expect(cells).to eq(['* item', '\\* item', '_x_ and \\'])
    end

    it 'leaves rows in a markdown script block to its own rendering' do
      markdown = "<script type=\"text/markdown\">\n| a | \\* b |\n|---|---|\n</script>\n"
      expect(process_markdown(processor, markdown)).to eq(markdown)
    end

    it 'still renders emphasis, links and code in cells' do
      cells = last_cells("| h | h |\n|---|---|\n| a | *em* **b** [l](/x) `c*d` |\n")
      expect(cells).to eq(['<em>em</em> <strong>b</strong> <a href="/x">l</a> <code class="language-plaintext highlighter-rouge">c*d</code>'])
    end
  end

  describe 'nested html tables' do
    # the reproduction from #97: a table in a cell, after a blank line
    nested = <<~HTML
      <table>
        <tr>
          <td>test</td>
          <td>test</td>
        </tr>
        <tr>
          <td>test</td>
          <td>
            <span>test</span>

            <table>
              <tr>
                <td>a</td>
                <td>b</td>
                <td>c</td>
              </tr>
            </table>
          </td>
        </tr>
      </table>
    HTML

    it 'keeps a table nested in a cell' do
      outer = render_markdown(processor, nested).at('table')
      inner = outer.at('td table')
      expect(inner).not_to be_nil
      expect(inner.css('td').map(&:text)).to eq(%w(a b c))
      expect(outer.text).not_to include('<table')
    end

    it "keeps the outer table's own rows and cells" do
      outer = render_markdown(processor, nested).at('table')
      rows = outer.xpath('./tbody/tr | ./tr')
      expect(rows.map { |row| row.xpath('./td').size }).to eq([2, 2])
      expect(rows.last.at_xpath('./td[2]/span').text).to eq('test')
    end

    it "leaves an html table in a cell of a markdown table alone" do
      html = '<table data-spaceship-table="1"><tr><td>x</td><td><table><tr><td>1</td></tr><tr><td>^^</td></tr></table></td></tr></table>'
      outer = process_html(processor, html).at('table')
      inner = outer.at('td table')
      expect(inner.css('td').map { |td| [td.text, td['rowspan']] }).to eq([['1', nil], ['^^', nil]])
      expect(outer.xpath('./tbody/tr | ./tr').size).to eq(1)
    end
  end

  describe 'escaped html in cells' do
    def cell(text)
      table("| h |\n|---|\n| #{text} |\n").at('td')
    end

    it 'keeps an escaped script tag as text' do
      td = cell('&lt;script&gt;alert(1)&lt;/script&gt;')
      expect([td.at('script'), td.text]).to eq([nil, '<script>alert(1)</script>'])
    end

    it 'keeps escaped tags as text, as plain kramdown does' do
      td = cell('&lt;b&gt;not bold&lt;/b&gt;')
      expect([td.at('b'), td.text]).to eq([nil, '<b>not bold</b>'])
    end

    it 'keeps backslash-escaped tags as text' do
      td = cell('\\<em>x\\</em>')
      expect([td.at('em'), td.text]).to eq([nil, '<em>x</em>'])
    end

    it 'keeps an escaped tag next to raw html' do
      td = cell('<b>bold</b> &lt;i&gt;')
      expect([td.at('b')&.text, td.at('i'), td.text]).to eq(['bold', nil, 'bold <i>'])
    end

    it 'keeps a raw html block written after text in a cell' do
      td = cell('see <div class="x">*y*</div>')
      expect([td.at('div.x')&.text, td.text]).to eq(['y', 'see y'])
    end
  end

  describe '^^ after a multiline row' do
    it 'merges into the cells of the multiline row' do
      rows = body_rows("| a | b |\n|---|---|\n| a1 | b1 \\\n| a2 | b2 |\n| ^^ a3 | b3 |\n")
      first = rows.first.css('td')
      expect(first.map { |td| squish(td) }).to eq(['a1 a2 a3', 'b1 b2'])
      expect(first.map { |td| td['rowspan'] }).to eq(['2', nil])
      expect(cell_texts(rows.last)).to eq(['b3'])
    end

    it 'keeps the content of a row made only of ^^ cells' do
      rows = body_rows("| a | b |\n|---|---|\n| a1 | b1 \\\n| a2 | b2 |\n| ^^ a3 | ^^ b3 |\n")
      expect(rows.size).to eq(1)
      expect(rows.first.css('td').map { |td| [squish(td), td['rowspan']] })
        .to eq([['a1 a2 a3', nil], ['b1 b2 b3', nil]])
    end
  end

  describe 'indented code blocks' do
    it 'leaves table rows in a code block indented with spaces alone' do
      doc = render_markdown(processor, "Text\n\n    | a | *b* ||\n    | : c : |\n")
      expect(doc.at('pre').text).to eq("| a | *b* ||\n| : c : |\n")
    end

    it 'leaves table rows in a code block indented with a tab alone' do
      doc = render_markdown(processor, "\t| a | *b* ||\n")
      expect(doc.at('pre').text).to eq("| a | *b* ||\n")
    end

    it 'still handles a table indented as list item content' do
      doc = render_markdown(processor, "- item\n\n    | a | b |\n    |---|---|\n    | 1 ||\n")
      expect(doc.at('li table td')['colspan']).to eq('2')
    end
  end

  describe 'alignment markers' do
    def aligned(cell)
      table("| h |\n|---|\n| #{cell} |\n").at('td')
    end

    it 'leaves a cell made of an emoji shortcode alone' do
      td = aligned(':white_check_mark:')
      expect([td.text, td['style']]).to eq([':white_check_mark:', nil])
    end

    it 'keeps a shortcode closing the text' do
      td = aligned('done :x:')
      expect([td.text, td['style']]).to eq(['done :x:', nil])
    end

    it 'keeps a trailing colon written next to the text' do
      td = aligned('10:')
      expect([td.text, td['style']]).to eq(['10:', nil])
    end

    it 'aligns a shortcode wrapped in markers' do
      td = aligned(': :x: :')
      expect([td.text, td['style']]).to eq([':x:', 'text-align: center'])
    end

    it 'keeps inline html in an aligned cell' do
      td = aligned(': <b>x</b> :')
      expect([td.at('b')&.text, td['style']]).to eq(['x', 'text-align: center'])
    end
  end

  describe 'html tables' do
    it 'leaves a table written in html alone' do
      doc = render_markdown(processor, "<table><tr><td>: a :</td><td>b ||</td></tr><tr><td>^^</td><td>c</td></tr></table>\n")
      expect(doc.css('td').map { |td| [td.text, td['style'], td['colspan'], td['rowspan']] })
        .to eq([[': a :', nil, nil, nil], ['b ||', nil, nil, nil], ['^^', nil, nil, nil], ['c', nil, nil, nil]])
    end

    it 'handles a markdown table and removes its marker' do
      doc = render_markdown(processor, "| a | b |\n|---|---|\n| 1 ||\n")
      expect(doc.at('td')['colspan']).to eq('2')
      expect(doc.to_html).not_to include('spaceship')
    end

    it 'handles a table in a block quote' do
      doc = render_markdown(processor, "> | a | b |\n> |---|---|\n> | 1 ||\n")
      expect(doc.at('blockquote td')['colspan']).to eq('2')
    end

    it 'leaves no marker on other elements or in html blocks' do
      doc = render_markdown(processor, "# a | b\n\n<div>\nx | y\n</div>\n\n| a |\n|---|\n| 1 |\n")
      expect(doc.to_html).not_to include('spaceship')
      expect(doc.at('div').text.strip).to eq('x | y')
    end

    it 'handles a table marked in the markdown stage' do
      html = '<table data-spaceship-table="1"><tr><td>a ||</td><td></td></tr></table>'
      doc = process_html(processor, html)
      expect([doc.at('td')['colspan'], doc.at('table')['data-spaceship-table']]).to eq(['2', nil])
    end
  end

  describe 'colspan that would drop content' do
    it 'keeps every cell of | a || b | c | in a 3-column table' do
      out = nil
      log = logged { out = body_rows("| x | y | z |\n|---|---|---|\n| a || b | c |\n") }
      expect(out.first.css('td').map { |td| [squish(td), td['colspan']] })
        .to eq([['a', nil], ['b', nil], ['c', nil]])
      expect(log.scan(/colspan/i).size).to eq(1)
    end

    it 'keeps every cell of || x | y |' do
      rows = body_rows("| x | y | z |\n|---|---|---|\n|| x | y |\n")
      expect(rows.first.css('td').map { |td| [squish(td), td['colspan']] })
        .to eq([['', nil], ['x', nil], ['y', nil]])
    end

    it 'warns once per page' do
      log = logged { body_rows("| x | y | z |\n|---|---|---|\n| a || b | c |\n| d || e | f |\n") }
      expect(log.scan(/colspan/i).size).to eq(1)
    end

    it 'limits a colspan to the columns of the table' do
      td = body_rows("| a | b |\n|---|---|\n| x ||||\n").first.at('td')
      expect([squish(td), td['colspan']]).to eq(['x', '2'])
    end
  end

  describe 'rows made only of ^^ cells' do
    it 'removes the empty row and its rowspan' do
      rows = body_rows("| a | b |\n|---|---|\n| x | y |\n| ^^ | ^^ |\n")
      expect(rows.size).to eq(1)
      expect(rows.first.css('td').map { |td| td['rowspan'] }).to eq([nil, nil])
    end

    it 'decreases the rowspan of cells covering the removed row' do
      rows = body_rows("| a | b |\n|---|---|\n| x | y |\n| ^^ | ^^ |\n| ^^ | z |\n")
      expect(rows.size).to eq(2)
      expect(rows.first.css('td').map { |td| td['rowspan'] }).to eq(['2', nil])
      expect(rows.css('tr:empty')).to be_empty
    end
  end

  describe 'header scope' do
    it 'sets scope="col" on header cells' do
      expect(table("| a | b |\n|---|---|\n| 1 | 2 |\n").css('thead th').map { |th| th['scope'] }).to eq(%w(col col))
    end

    it 'sets scope="colgroup" on a header cell spanning columns' do
      expect(table("| a ||\n|---|---|\n| 1 | 2 |\n").at('thead th')['scope']).to eq('colgroup')
    end

    it 'keeps a scope set by an attribute list' do
      expect(table("| a {: scope=\"row\"} |\n|---|\n| 1 |\n").at('thead th')['scope']).to eq('row')
    end

    it 'sets scope="row" on header cells in body rows' do
      html = '<table data-spaceship-table="1"><tbody><tr><th>h</th><td>x</td></tr></tbody></table>'
      expect(process_html(processor, html).at('tbody th')['scope']).to eq('row')
    end
  end

  describe 'event handler attributes in attribute lists' do
    it 'drops on* attributes from an IAL and keeps the rest' do
      td = nil
      log = logged { td = table("| h |\n|---|\n| c {: onclick=\"alert(1)\" .x style=\"color: red\"} |\n").at('td') }
      expect([td['onclick'], td['class'], td['style']]).to eq([nil, 'x', 'color: red'])
      expect(log).to include('onclick')
    end

    it 'drops on* attributes from a definition, warning once' do
      tds = nil
      log = logged { tds = table("{:ev: onMouseOver=\"x()\" .y}\n\n| h |\n|---|\n| c {: ev} |\n| d {: ev} |\n").css('td') }
      expect(tds.map { |td| [td['onmouseover'], td['class']] }).to eq([[nil, 'y'], [nil, 'y']])
      expect(log.scan(/attribute/i).size).to eq(1)
    end
  end

  it 'merges a ^^ cell into an empty cell without a line break' do
    td = body_rows("| a | b |\n|---|---|\n| | 1 |\n| ^^ y | 2 |\n").first.at('td')
    expect([td.inner_html.strip, td['rowspan']]).to eq(%w(y 2))
  end

  describe 'skip checks' do
    it 'needs a pipe or an attribute list in markdown' do
      expect(['a | b', '{:r: .x}', 'plain'].map { |m| processor.markdown_may_apply?(m) })
        .to eq([true, true, false])
    end

    it 'reads an empty cell as empty html' do
      cell = Nokogiri::HTML5.fragment('<table><tr><td></td></tr></table>').at('td')
      expect(processor.cell_html(cell)).to eq('')
    end

    it 'needs a table marked in the markdown stage in html' do
      expect(['<table data-spaceship-table="1">', '<TABLE>', '<p>x</p>'].map { |h| processor.html_may_apply?(h) })
        .to eq([true, false, false])
    end
  end
end
