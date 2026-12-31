# frozen_string_literal: true

# README "1. Table Usage": every example is the README snippet, rendered
# through the whole pipeline.
RSpec.describe 'Table usage (README)' do
  def rows(doc, section = 'tbody')
    doc.css("table #{section} tr")
  end

  def cells(row)
    row.css('th, td')
  end

  describe 'Rowspan and Colspan' do
    let(:doc) do
      render_page(<<~MD)
        |              Stage | Direct Products | ATP Yields |
        | -----------------: | --------------: | ---------: |
        |         Glycolysis |          2 ATP              ||
        | ^^                 |          2 NADH |   3--5 ATP |
        | Pyruvaye oxidation |          2 NADH |      5 ATP |
        |  Citric acid cycle |          2 ATP              ||
        | ^^                 |          6 NADH |     15 ATP |
        | ^^                 |         2 FADH2 |      3 ATP |
        |                               30--32 ATP        |||
      MD
    end

    it 'merges a cell with the cells above marked ^^ into a rowspan' do
      glycolysis = cells(rows(doc)[0]).first
      expect([squish(glycolysis), glycolysis['rowspan']]).to eq(['Glycolysis', '2'])
    end

    it 'spans three rows for two ^^ markers' do
      citric = cells(rows(doc)[3]).first
      expect([squish(citric), citric['rowspan']]).to eq(['Citric acid cycle', '3'])
    end

    it 'turns trailing empty cells (||) into a colspan' do
      atp = cells(rows(doc)[0])[1]
      expect([squish(atp), atp['colspan']]).to eq(['2 ATP', '2'])
    end

    it 'spans the whole row for |||' do
      total = cells(rows(doc).last)
      expect(total.map { |c| [squish(c), c['colspan']] }).to eq([['30–32 ATP', '3']])
    end

    it 'removes the merged cells from following rows' do
      expect(rows(doc).map { |row| cells(row).size }).to eq([2, 2, 3, 2, 2, 2, 1])
    end

    it 'keeps the column alignment on every cell' do
      aligns = doc.css('table td, table th').map { |c| c['style'] }.uniq
      expect(aligns).to eq(['text-align: right'])
    end

    it 'does not add line breaks for empty merged cells' do
      expect(cells(rows(doc)[0]).first.css('br')).to be_empty
    end
  end

  describe 'Multiline' do
    let(:doc) do
      render_page(<<~MD)
        | :    Easy Multiline   : |||
        | :----- | :----- | :------ |
        | Apple  | Banana | Orange  \\
        | Apple  | Banana | Orange  \\
        | Apple  | Banana | Orange
        | Apple  | Banana | Orange  \\
        | Apple  | Banana | Orange  |
        | Apple  | Banana | Orange  |
      MD
    end

    it 'joins rows ending with a backslash into one row' do
      expect(rows(doc).size).to eq(3)
    end

    it 'separates the joined lines with <br>' do
      first = cells(rows(doc)[0]).first
      expect([first.css('br').size, squish(first)]).to eq([2, 'Apple Apple Apple'])
    end

    it 'stops joining at a row without a trailing backslash' do
      expect(cells(rows(doc)[1]).map { |c| squish(c) }).to eq(['Apple Apple', 'Banana Banana', 'Orange Orange'])
    end

    it 'centers and spans a header written as | : text : |||' do
      header = doc.at('thead th')
      expect([squish(header), header['colspan'], header['style']])
        .to eq(['Easy Multiline', '3', 'text-align: center'])
    end
  end

  describe 'Headerless' do
    let(:doc) do
      render_page(<<~MD)
        |--|--|--|--|--|--|--|--|
        |♜| |♝|♛|♚|♝|♞|♜|
        | |♟|♟|♟| |♟|♟|♟|
        |♖|♘|♗|♕|♔| | |♖|
      MD
    end

    it 'renders a table without <thead>' do
      expect(doc.at('table thead')).to be_nil
    end

    it 'keeps every body row and cell' do
      expect(rows(doc).map { |row| cells(row).size }).to eq([8, 8, 8])
    end

    it 'keeps empty cells' do
      expect(squish(cells(rows(doc)[0])[1])).to eq('')
    end
  end

  describe 'Cell Alignment' do
    let(:doc) do
      render_page(<<~MD)
        | :        Fruits \\|\\| Food       : |||
        | :--------- | :-------- | :--------  |
        | Apple      | : Apple : | Apple      \\
        | Banana     |   Banana  | Banana     \\
        | Orange     |   Orange  | Orange     |
        | :   Rowspan is 4    : || How's it?  |
        |^^    A. Peach         ||   1. Fine :|
        |^^    B. Orange        ||^^ 2. Bad   |
        |^^    C. Banana        ||  It's OK!  |
      MD
    end

    it 'keeps escaped pipes as text' do
      expect(squish(doc.at('thead th'))).to eq('Fruits || Food')
    end

    it 'centers a cell written as : text :' do
      expect(cells(rows(doc)[0])[1]['style']).to eq('text-align: center')
    end

    it 'falls back to the column alignment' do
      expect(cells(rows(doc)[0])[0]['style']).to eq('text-align: left')
    end

    it 'right-aligns a cell written as text :' do
      fine = cells(rows(doc)[2]).first
      expect([fine['style'], squish(fine)]).to eq(['text-align: right', 'Fine Bad'])
    end

    it 'combines rowspan and colspan in one cell' do
      big = cells(rows(doc)[1]).first
      # 3: the row of ^^ cells only is removed
      expect([big['rowspan'], big['colspan'], big['style']]).to eq(['3', '2', 'text-align: center'])
    end

    it 'leaves no row without cells' do
      expect(rows(doc).map { |row| cells(row).size }).to eq([3, 2, 1, 1])
    end

    it 'joins the merged rows of a spanning cell with <br>' do
      big = cells(rows(doc)[1]).first
      expect(squish(big)).to eq('Rowspan is 4 A. Peach B. Orange C. Banana')
    end
  end

  describe 'Cell Markdown' do
    let(:doc) do
      render_page(<<~MD)
        | :                   MathJax \\|\\| Image                 : |||
        | :------------ | :-------- | :----------------------------- |
        | Apple         | : Apple : | Apple                          \\
        | Banana        | Banana    | Banana                         \\
        | Orange        | Orange    | Orange                         |
        | :     Rowspan is 4     : || :        How's it?           : |
        | ^^     A. Peach          ||    1. ![example][cell-image]   |
        | ^^     B. Orange         || ^^ 2. $I = \\int \\rho R^{2} dV$ |
        | ^^     C. Banana         || **It's OK!**                   |

        [cell-image]: https://jekyllrb.com/img/octojekyll.png "An exemplary image"
      MD
    end

    it 'renders a reference-style image inside a cell' do
      img = doc.at('table img')
      expect([img['src'], img['title'], img['alt']])
        .to eq(['https://jekyllrb.com/img/octojekyll.png', 'An exemplary image', 'example'])
    end

    it 'renders an ordered list inside a merged cell' do
      expect(doc.css('table ol li').size).to eq(2)
    end

    it 'keeps math expressions for MathJax' do
      expect(doc.at('table ol').text).to include('$I = \int \rho R^{2} dV$')
    end

    it 'leaves no row without cells' do
      expect(rows(doc).map { |row| cells(row).size }).to eq([3, 2, 1, 1])
    end

    it 'spans the merged cell over the rows left' do
      big = cells(rows(doc)[1]).first
      expect([big['rowspan'], big['colspan']]).to eq(%w(3 2))
    end

    it 'renders bold text inside a cell' do
      expect(squish(doc.at('table strong'))).to eq('It’s OK!')
    end
  end

  describe 'Cell Inline Attributes' do
    let(:doc) do
      render_page(<<~MD)
        {:color-style: style="background: black;"}
        {:color-style: style="color: white;"}
        {:text-style: style="font-weight: 800; text-decoration: underline;"}

        |:             Here's an Inline Attribute Lists example                :||||
        | ------- | ------------------ | -------------------- | ------------------ |
        |:       :|:  <div style="color: red;"> &lt; Normal HTML Block > </div> :|||
        | ^^      |   Red    {: .cls style="background: orange" }                |||
        | ^^ IALs |   Green  {: #id style="background: green; color: white" }    |||
        | ^^      |   Blue   {: style="background: blue; color: white" }         |||
        | ^^      |   Black  {: color-style text-style }                         |||
      MD
    end

    def cell(text)
      doc.css('table td').find { |c| squish(c) == text }
    end

    it 'applies classes and styles from an IAL' do
      expect([cell('Red')['class'], cell('Red')['style']]).to eq(['cls', 'background: orange'])
    end

    it 'applies an id from an IAL' do
      expect(cell('Green')['id']).to eq('id')
    end

    it 'applies attribute definitions referenced by name, merging repeated ALDs' do
      expect(cell('Black')['style']).to eq(
        'background: black;color: white;font-weight: 800; text-decoration: underline;'
      )
    end

    it 'removes the IAL text from the cell' do
      expect(doc.at('table').text).not_to include('{:')
    end

    it 'keeps html blocks inside cells' do
      expect(doc.at('table td div[style="color: red;"]')).not_to be_nil
    end
  end

  # not a README example: math in a cell, with the default processors
  describe 'Math in cells' do
    def cell(text)
      render_page("| h |\n|---|\n| #{text} |\n").at('td')
    end

    it 'keeps $...$ math as written' do
      td = cell('$p*q*r$')
      expect([td.at('em'), td.text]).to eq([nil, '$p*q*r$'])
    end

    it 'keeps \\(...\\) math as written, rendering the text around it' do
      td = cell('\\(p*q*r\\) and *e*')
      expect([td.at('em')&.text, td.text]).to eq(['e', '\\(p*q*r\\) and e'])
    end

    it 'keeps backslashes and html special characters in math' do
      expect(cell('$a \\\\ b < c_1 * d_2$').text).to eq('$a \\\\ b < c_1 * d_2$')
    end
  end
end
