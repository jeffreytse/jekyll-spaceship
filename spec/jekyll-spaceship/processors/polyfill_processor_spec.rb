# frozen_string_literal: true

RSpec.describe Jekyll::Spaceship::PolyfillProcessor do
  subject(:processor) { described_class.new }

  def polyfill(markdown)
    process_markdown(processor, markdown)
  end

  # Markdown through the polyfill, kramdown and the polyfill again
  def rendered(markdown, config = {})
    processor = described_class.new
    processor.instance_variable_set(:@config, { 'highlight' => true }.merge(config))
    render_markdown(processor, markdown).at('body').inner_html.strip
  end

  # What plain kramdown makes of it, serialized the same way
  def plain(markdown)
    Nokogiri::HTML5(markdown_to_html(markdown)).at('body').inner_html.strip
  end

  def text_of(html)
    Nokogiri::HTML5.fragment(html).text
  end

  describe 'escaped ordered list' do
    it "becomes kramdown's own escape" do
      expect(polyfill('\\1. not a list')).to eq('1\\. not a list')
    end

    it 'renders the number as text, with no list and nothing invisible' do
      html = markdown_to_html(polyfill('\\1. not a list'))
      expect(html).not_to include('<ol>')
      expect(html.strip).to eq('<p>1. not a list</p>')
    end

    it 'keeps the leading indentation' do
      expect(polyfill('  \\2. indented')).to eq('  2\\. indented')
    end

    it 'works at the end of a line, in a blockquote and after a bullet' do
      expect(rendered('\\1.')).to eq('<p>1.</p>')
      expect(text_of(rendered("> \\1. quoted\n>\n> > \\2. nested"))).to include('1. quoted', '2. nested')
      expect(rendered("> \\1. quoted")).not_to include('<ol>')
      html = rendered('- \\3. bullet')
      expect(html).not_to include('<ol>')
      expect(text_of(html).strip).to eq('3. bullet')
    end

    it 'works in a list item continued after a blank line' do
      html = rendered("- item\n\n    \\2. continued")
      expect(html).not_to include('<ol>', '<pre>')
      expect(text_of(html)).to include('2. continued')
    end

    it 'leaves real ordered lists alone' do
      expect(polyfill('1. a list')).to eq('1. a list')
    end

    it 'leaves double-escaped backslashes alone' do
      expect(polyfill('\\\\1. text')).to eq('\\\\1. text')
    end

    it 'leaves a backslash before a number in the middle of a line alone' do
      text = 'regex \\1.foo and path C:\\dir\\2.txt here'
      expect(polyfill(text)).to eq(text)
      expect(rendered(text)).to eq(plain(text))
    end

    it 'needs a space or the end of the line after the number' do
      expect(polyfill('\\1.foo')).to eq('\\1.foo')
      expect(polyfill("\\1.txt\n\\2.\tx")).to eq("\\1.txt\n2\\.\tx")
    end

    it 'leaves URLs, alt and attribute text alone' do
      markdown = <<~MD
        [link](https://example.com/a\\1.html) and <https://example.com/b\\1.html>

        ![alt \\1. x](/img.png "t \\1. t")

        <span title="\\1. t">raw</span>
      MD
      expect(polyfill(markdown)).to eq(markdown)
      expect(rendered(markdown)).to eq(plain(markdown))
    end

    it 'leaves fenced, tilde and indented code as written' do
      markdown = <<~MD
        `\\1. span`

        ```
        \\1. backtick
        ```

        ~~~
        \\1. tilde
        a \\== b
        ~~~

        > ~~~
        > \\1. quoted tilde
        > ~~~

        para:

            \\1. indented
            a \\== b
      MD
      markdown += "\n\t\\2. tab\n"
      expect(polyfill(markdown)).to eq(markdown)
      expect(rendered(markdown)).to eq(plain(markdown))
    end

    it 'leaves display math spanning lines as written' do
      markdown = "$$\n\\1. a \\== b\n$$\n"
      expect(polyfill(markdown)).to eq(markdown)
    end

    it 'shows the number without the backslash in an html block, which kramdown leaves as it is' do
      html = rendered("<div>\n\\1. in a div\n</div>")
      expect(html).not_to include('\\', '<ol>', "\u2063")
      expect(text_of(html).strip).to eq('1. in a div')
    end

    it 'still escapes after an indented code block ends' do
      expect(polyfill("    code\n\n\\1. text")).to eq("    code\n\n1\\. text")
    end

    it 'leaves an indented line continuing a paragraph alone as text' do
      expect(polyfill("para\n    \\1. lazy")).to eq("para\n    1\\. lazy")
    end

    it 'escapes in CJK text at the start of a line' do
      expect(rendered('\\1. 中文测试')).to eq('<p>1. 中文测试</p>')
      expect(polyfill('中文\\1.测试')).to eq('中文\\1.测试')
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

    it 'is not set for an escape inside code' do
      polyfill("~~~\n\\1. x\n~~~")
      expect(processor.handled).to be_falsey
    end
  end

  it 'runs before other processors' do
    expect(processor.priority).to eq(30)
  end

  # #92: ==text== highlights text, as in Typora, Obsidian and markdown-it
  describe 'highlight' do
    def highlighted(markdown, config = {})
      rendered(markdown, config)
    end

    def html_highlighted(body)
      processor = described_class.new
      processor.instance_variable_set(:@config, { 'highlight' => true })
      process_html(processor, body).at('body').inner_html.strip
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

    it 'highlights spans next to each other and around elements' do
      expect(highlighted('==a==*b*==c== and ==*d*==')).to eq(
        '<p><mark>a</mark><em>b</em><mark>c</mark> and <mark><em>d</em></mark></p>'
      )
    end

    it 'highlights across a hard line break' do
      expect(highlighted("==one  \ntwo==")).to eq("<p><mark>one<br>\ntwo</mark></p>")
    end

    it 'highlights CJK text' do
      expect(highlighted('中文：==中文高亮== 和 ==高亮==。'))
        .to eq('<p>中文：<mark>中文高亮</mark> 和 <mark>高亮</mark>。</p>')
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
      expect(text_of(html)).to eq('==not marked== but this')
    end

    it 'leaves a double-escaped \\\\== to kramdown' do
      markdown = 'a \\\\== b'
      expect(polyfill(markdown)).to eq(markdown)
      expect(highlighted(markdown)).to eq(plain(markdown))
    end

    it 'leaves \\== in code as written' do
      markdown = "~~~\na \\== b\n~~~\n\n    c \\== d\n"
      expect(polyfill(markdown)).to eq(markdown)
      expect(highlighted(markdown)).to eq(plain(markdown))
    end

    it 'leaves \\== in alt text, link titles and html attributes as kramdown has it' do
      markdown = <<~MD
        ![alt \\== x](/img.png "t \\== t") [l](/a "u \\== v")

        <span title="a \\== b">x</span>
      MD
      html = highlighted(markdown)
      expect(html).to eq(plain(markdown))
      expect(html).not_to include('&lt;!--', '<!--')
    end

    it 'keeps an escaped \\== in a heading as text' do
      html = highlighted('## Heading \\== eq')
      expect(text_of(html)).to eq('Heading == eq')
    end

    it 'can be turned off' do
      expect(highlighted('==a==', 'highlight' => false)).to eq('<p>==a==</p>')
    end

    it 'is on by default' do
      expect(described_class.config['highlight']).to be true
    end

    describe 'and math' do
      it 'does not highlight inside or across $...$' do
        expect(highlighted('$a==b$ and $c==d$ end.')).to eq('<p>$a==b$ and $c==d$ end.</p>')
        expect(highlighted('==a $x== y$')).not_to include('<mark>')
      end

      it 'can hold math' do
        expect(highlighted('==see $x$ now==')).to eq('<p><mark>see $x$ now</mark></p>')
      end

      it 'does not highlight inside $$...$$, \\(...\\) and \\[...\\]' do
        ['$$a==b$$ and $$c==d$$', '\\(p==q\\) and \\(r==s\\)', '\\[p==q\\] and \\[r==s\\]'].each do |text|
          expect(html_highlighted("<p>#{text}</p>")).to eq("<p>#{text}</p>"), text
        end
      end

      it 'does not take an escaped \\$ for a delimiter' do
        expect(html_highlighted('<p>a \\$x ==y== z$ b</p>')).to eq('<p>a \\$x <mark>y</mark> z$ b</p>')
      end

      it 'does not take a price for math' do
        expect(highlighted('costs $5 or ==less== at $4')).to include('<mark>less</mark>')
      end

      # what counts as math is what mathjax-processor takes for math
      it 'highlights in $ ... $ with whitespace just inside, unless mathjax allows it' do
        expect(highlighted('a $ x ==y== z $ b')).to include('<mark>y</mark>')
        Jekyll::Spaceship::Config.class_variable_get(:@@store)['mathjax-processor'] =
          { 'dollars' => { 'allow_space' => true } }
        expect(highlighted('a $ x ==y== z $ b')).not_to include('<mark>')
      end

      it 'leaves math scripts alone' do
        body = '<script type="math/tex; mode=display">a==b==c</script><p>==x==</p>'
        expect(html_highlighted(body)).to eq(
          '<script type="math/tex; mode=display">a==b==c</script><p><mark>x</mark></p>'
        )
      end
    end

    describe 'speed' do
      def timed(markdown)
        started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
        html = highlighted(markdown)
        [html, Process.clock_gettime(Process::CLOCK_MONOTONIC) - started]
      end

      it 'handles thousands of highlights in a paragraph' do
        html, seconds = timed('==a== ' * 3000)
        expect(html.scan('<mark>').size).to eq(3000)
        expect(seconds).to be < 1
      end

      it 'handles thousands of unmatched markers' do
        _, seconds = timed('x ==y *e* ' * 3000)
        expect(seconds).to be < 1
        _, seconds = timed('==y ' * 3000)
        expect(seconds).to be < 1
      end
    end
  end

  describe 'skip check' do
    it 'needs an escaped list number in markdown' do
      expect(['\\1. x', 'plain'].map { |m| processor.markdown_may_apply?(m) }).to eq([true, false])
    end

    it 'skips markdown with other backslashes' do
      expect(['a \\* b', '\\\\1. x', '\\1 x', 'C:\\dir\\2.txt'].map { |m| processor.markdown_may_apply?(m) })
        .to eq([false, false, false, false])
    end
  end
end
