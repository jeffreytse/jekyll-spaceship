# frozen_string_literal: true

RSpec.describe Jekyll::Spaceship::AnchorProcessor do
  subject(:processor) { configured({}) }

  def configured(config)
    build_processor(described_class, config)
  end

  def render(markdown, using: processor, head: '')
    process_html(using, markdown_to_html(markdown), head: head)
  end

  def anchors(doc)
    doc.css('body a.anchor')
  end

  describe 'anchor links' do
    it 'adds a link after the heading text' do
      heading = render("## Install\n").at('h2')
      link = heading.element_children.last
      expect(link.name).to eq('a')
      expect(link['class']).to eq('anchor')
      expect(link['href']).to eq('#install')
      expect(link['aria-label']).to eq('Link to Install')
      expect(link.text).to eq('#')
      expect(heading.children.first.text).to eq('Install')
    end

    it 'handles h2 to h6 by default, not h1' do
      doc = render((1..6).map { |n| "#{'#' * n} Level #{n}\n\n" }.join)
      expect(doc.at('h1 a')).to be_nil
      (2..6).each { |n| expect(doc.at("h#{n} a.anchor")['href']).to eq("#level-#{n}") }
    end

    it 'uses the configured levels' do
      doc = render("# One\n\n## Two\n\n### Three\n", using: configured('levels' => [1, 3]))
      expect(doc.at('h1 a.anchor')).not_to be_nil
      expect(doc.at('h2 a.anchor')).to be_nil
      expect(doc.at('h3 a.anchor')).not_to be_nil
    end

    it 'accepts levels written as tag names' do
      doc = render("# One\n\n## Two\n", using: configured('levels' => %w[h1]))
      expect(doc.at('h1 a.anchor')).not_to be_nil
      expect(doc.at('h2 a.anchor')).to be_nil
    end

    it 'leaves headings without an id alone' do
      doc = process_html(processor, '<h2>No id</h2><h3 id="">Empty</h3>')
      expect(anchors(doc)).to be_empty
      expect(doc.at('head style')).to be_nil
    end

    it 'percent-encodes Unicode and spaces in the href' do
      doc = render("## Café 中文\n")
      expect(doc.at('h2')['id']).to eq('café-中文')
      expect(doc.at('h2 a.anchor')['href']).to eq('#caf%C3%A9-%E4%B8%AD%E6%96%87')

      doc = process_html(processor, '<h2 id="a b&c">A</h2>')
      expect(doc.at('h2 a.anchor')['href']).to eq('#a%20b&c')
    end

    it 'escapes the heading text in the aria label' do
      doc = process_html(processor, '<h2 id="x">Tom &amp; "Jerry" &lt;b&gt;</h2>')
      expect(doc.at('h2 a.anchor')['aria-label']).to eq('Link to Tom & "Jerry" <b>')
      expect(doc.to_html).to include('aria-label="Link to Tom &amp; &quot;Jerry&quot; &lt;b&gt;"')
    end

    it 'uses the text of nested inline elements, with whitespace collapsed' do
      doc = process_html(processor, "<h2 id=\"x\">Use <code>foo</code>\n  <em>now</em></h2>")
      expect(doc.at('h2 a.anchor')['aria-label']).to eq('Link to Use foo now')
    end
  end

  describe 'options' do
    it 'puts the link before the text with position: before' do
      heading = render("## Install\n", using: configured('position' => 'before')).at('h2')
      expect(heading.children.first.name).to eq('a')
      expect(heading.children.last.text).to eq('Install')
    end

    it 'uses a custom symbol and class' do
      doc = render("## Install\n", using: configured('symbol' => '¶', 'class' => 'permalink'))
      link = doc.at('h2 a.permalink')
      expect(link.text).to eq('¶')
      expect(doc.at('a.anchor')).to be_nil
      expect(doc.at('head style').text).to include('.permalink')
    end

    it 'skips headings inside excluded elements' do
      body = '<nav class="toc"><h2 id="toc">Contents</h2></nav><h2 id="a">A</h2>'
      doc = process_html(configured('exclude' => ['.toc']), body)
      expect(doc.at('#toc a')).to be_nil
      expect(doc.at('#a a.anchor')).not_to be_nil
    end

    it 'skips headings matching an excluded selector' do
      body = '<h2 id="a" class="no-anchor">A</h2><h2 id="b">B</h2>'
      doc = process_html(configured('exclude' => '.no-anchor'), body)
      expect(doc.at('#a a')).to be_nil
      expect(doc.at('#b a.anchor')).not_to be_nil
    end
  end

  describe 'idempotence' do
    it 'does not add a second link when run twice' do
      html = processor.on_handle_html(html_page(markdown_to_html("## Install\n")))
      doc = parse_html(configured({}).on_handle_html(html))
      expect(doc.css('h2 a.anchor').size).to eq(1)
      expect(doc.css('head style[data-spaceship="anchor"]').size).to eq(1)
    end

    it 'keeps a link the author wrote' do
      body = '<h2 id="x">X<a class="anchor" href="#x">§</a></h2>'
      doc = process_html(processor, body)
      expect(doc.css('h2 a').map(&:text)).to eq(['§'])
    end
  end

  describe 'styles' do
    it 'adds the default css to the head once, before site stylesheets' do
      doc = render("## A\n\n## B\n", head: '<link rel="stylesheet" href="/site.css">')
      styles = doc.css('head style[data-spaceship="anchor"]')
      expect(styles.size).to eq(1)
      expect(styles.first.next_element.name).to eq('link')
      css = styles.first.text
      expect(css).to include('.anchor')
      expect(css).to include('h2:hover>.anchor')
      expect(css).to include('.anchor:focus')
      expect(css).not_to include('display:none')
    end

    it 'puts the margin on the side next to the text' do
      after = render("## A\n").at('head style').text
      before = render("## A\n", using: configured('position' => 'before')).at('head style').text
      expect(after).to include('margin-left')
      expect(before).to include('margin-right')
    end

    it 'adds no css with css: false' do
      doc = render("## A\n", using: configured('css' => false))
      expect(doc.at('h2 a.anchor')).not_to be_nil
      expect(doc.at('head style')).to be_nil
    end
  end

  describe 'skip check' do
    it 'applies to html with an id on a heading' do
      expect(processor.html_may_apply?('<h2 id="x">X</h2>')).to be(true)
      expect(processor.html_may_apply?("<H3 class='a' id='x'>X</H3>")).to be(true)
    end

    it 'skips html without heading ids' do
      expect(processor.html_may_apply?('<h2>X</h2><p id="x">y</p>')).to be(false)
      expect(processor.html_may_apply?('<head></head><hr id="x">')).to be(false)
    end
  end

  describe 'with other processors' do
    it 'keeps emoji in the heading' do
      emoji = build_processor(Jekyll::Spaceship::EmojiProcessor)
      html = emoji.on_handle_html(html_page(markdown_to_html("## Hi :smile:\n")))
      doc = parse_html(processor.on_handle_html(html))
      heading = doc.at('h2')
      expect(heading.at('span.emoji')).not_to be_nil
      expect(heading.at('a.anchor')['aria-label']).to eq('Link to Hi 😄')
    end

    it 'labels the link with the character of an emoji image' do
      emoji = build_processor(Jekyll::Spaceship::EmojiProcessor, 'format' => 'image')
      html = emoji.on_handle_html(html_page(markdown_to_html("## Hi :smile: there\n")))
      heading = parse_html(processor.on_handle_html(html)).at('h2')
      expect(heading.at('img.emoji')).not_to be_nil
      expect(heading.at('a.anchor')['aria-label']).to eq('Link to Hi 😄 there')
    end

    it 'keeps math in the heading for MathJax' do
      mathjax = build_processor(Jekyll::Spaceship::MathjaxProcessor)
      html = processor.on_handle_html(html_page(markdown_to_html("## Square $x^2$\n")))
      doc = parse_html(mathjax.on_handle_html(html))
      expect(doc.at('h2').text).to include('$x^2$')
      expect(doc.at('h2 a.anchor')).not_to be_nil
      expect(doc.at('head').inner_html).to include('MathJax')
    end
  end
end
