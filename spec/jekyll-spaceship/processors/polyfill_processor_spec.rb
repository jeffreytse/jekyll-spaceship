# frozen_string_literal: true

RSpec.describe Jekyll::Spaceship::PolyfillProcessor do
  subject(:processor) { described_class.new }

  def polyfill(markdown)
    processor.on_handle_markdown(markdown)
  end

  describe 'escaped ordered list' do
    it 'replaces the escaping backslash with an invisible separator' do
      expect(polyfill('\\1. not a list')).to eq('&#8291;1. not a list')
    end

    it 'prevents kramdown from rendering an ordered list' do
      expect(markdown_to_html(polyfill('\\1. not a list'))).not_to include('<ol>')
    end

    it 'keeps the leading indentation' do
      expect(polyfill('  \\2. indented')).to eq('  &#8291;2. indented')
    end

    it 'leaves real ordered lists alone' do
      expect(polyfill('1. a list')).to eq('1. a list')
    end

    it 'leaves double-escaped backslashes alone' do
      expect(polyfill('\\\\1. text')).to eq('\\\\1. text')
    end
  end

  describe 'handled flag' do
    it 'is set when an escaped list was found' do
      polyfill('\\1. x')
      expect(processor.handled).to be true
    end

    it 'is not set otherwise' do
      polyfill('1. x')
      expect(processor.handled).to be_falsey
    end
  end

  it 'runs before other processors' do
    expect(processor.priority).to eq(30)
  end

  # #92: ==text== highlights text, as in Typora, Obsidian and markdown-it
  describe 'highlight' do
    def highlighted(markdown, config = {})
      processor = described_class.new
      processor.instance_variable_set(:@config, { 'highlight' => true }.merge(config))
      render_markdown(processor, markdown).at('body').inner_html.strip
    end

    it 'turns ==text== into <mark>' do
      expect(highlighted('a ==marked words== b')).to eq('<p>a <mark>marked words</mark> b</p>')
    end

    it 'keeps markdown inside the highlight' do
      expect(highlighted('==**bold** and [link](/x)=='))
        .to eq('<p><mark><strong>bold</strong> and <a href="/x">link</a></mark></p>')
    end

    it 'highlights several spans, in tables and lists too' do
      expect(highlighted('==a== and ==b==')).to eq('<p><mark>a</mark> and <mark>b</mark></p>')
      expect(highlighted("- ==x==\n  - ==y==")).to include('<mark>x</mark>', '<mark>y</mark>')
      expect(highlighted("| h |\n|---|\n| ==c== |")).to include('<td><mark>c</mark></td>')
    end

    it 'leaves code alone' do
      html = highlighted("`==a==`\n\n```\n==b==\n```\n\n~~~\n==c==\n~~~\n\n    ==d==\n")
      expect(html).not_to include('<mark>')
      expect(html.scan('==').size).to eq(8)
    end

    it 'needs text right inside the markers' do
      ['a == b == c', '== a==', '==a ==', 'x === y === z', '===='].each do |text|
        expect(highlighted(text)).not_to include('<mark>'), text
      end
    end

    it 'does not highlight across paragraphs' do
      expect(highlighted("==a\n\nb==")).not_to include('<mark>')
    end

    it 'keeps an escaped \\== as text' do
      html = highlighted('\\==not marked== but ==this==')
      expect(html).to include('<mark>this</mark>')
      expect(Nokogiri::HTML5.fragment(html).text).to eq('==not marked== but this')
    end

    it 'can be turned off' do
      expect(highlighted('==a==', 'highlight' => false)).to eq('<p>==a==</p>')
    end

    it 'is on by default' do
      expect(described_class.config['highlight']).to be true
    end
  end

  describe 'skip check' do
    it 'needs an escaped list number in markdown' do
      expect(['\\1. x', 'plain'].map { |m| processor.markdown_may_apply?(m) }).to eq([true, false])
    end

    it 'skips markdown with other backslashes' do
      expect(['a \\* b', '\\\\1. x', '\\1 x'].map { |m| processor.markdown_may_apply?(m) })
        .to eq([false, false, false])
    end
  end
end
