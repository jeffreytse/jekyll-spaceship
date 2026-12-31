# frozen_string_literal: true

RSpec.describe Jekyll::Spaceship::FigureProcessor do
  subject(:processor) { build_processor(described_class) }

  # html stage only: figures need no markdown stage
  def render(markdown, using: processor)
    process_html(using, markdown_to_html(markdown))
  end

  def figure(markdown, using: processor)
    render(markdown, using: using).at('figure')
  end

  describe 'defaults' do
    it 'uses the figure class, drops the title and adds no stylesheet' do
      expect(described_class.config).to eq('class' => 'figure', 'keep_title' => false, 'css' => false)
    end

    it 'runs after the media processor, and before the emoji processor so captions get emoji' do
      expect(processor.priority).to be < Jekyll::Spaceship::MediaProcessor.new.priority
      expect(processor.priority).to be > Jekyll::Spaceship::EmojiProcessor.new.priority
    end
  end

  describe 'titled images alone in a paragraph' do
    it 'become a figure with the title as caption' do
      node = figure(%(![A cat asleep](cat.png "My cat, Sunday afternoon")\n))
      expect(node['class']).to eq('figure')
      expect(node.parent.name).to eq('body')
      expect(node.element_children.map(&:name)).to eq(%w[img figcaption])
      img = node.at('img')
      expect(img['src']).to eq('cat.png')
      expect(img['alt']).to eq('A cat asleep')
      expect(img['title']).to be_nil
      expect(node.at('figcaption').text).to eq('My cat, Sunday afternoon')
    end

    it 'replaces the paragraph' do
      doc = render(%(![cat](cat.png "Cat")\n))
      expect(doc.at('p')).to be_nil
    end

    it 'keeps the link around a linked image' do
      node = figure(%([![cat](cat.png "Cat")](https://example.com/cat)\n))
      expect(node.element_children.map(&:name)).to eq(%w[a figcaption])
      expect(node.at('a')['href']).to eq('https://example.com/cat')
      expect(node.at('a > img')['src']).to eq('cat.png')
      expect(node.at('figcaption').text).to eq('Cat')
    end

    it 'keeps an id and classes set on the paragraph' do
      node = figure(%(![cat](cat.png "Cat")\n{: #fig1 .wide}\n))
      expect(node['id']).to eq('fig1')
      expect(node['class']).to eq('figure wide')
    end

    it 'keeps attributes set on the image' do
      node = figure(%(![cat](cat.png "Cat"){: .round width="200"}\n))
      expect(node.at('img')['class']).to eq('round')
      expect(node.at('img')['width']).to eq('200')
    end

    it 'escapes the caption' do
      node = figure(%(![x](x.png "<b>bold</b> & co")\n))
      expect(node.at('figcaption').text).to eq('<b>bold</b> & co')
      expect(node.at('figcaption b')).to be_nil
      expect(node.at('figcaption').inner_html).to eq('&lt;b&gt;bold&lt;/b&gt; &amp; co')
    end

    it 'trims the caption' do
      node = figure(%(![x](x.png "  spaced  ")\n))
      expect(node.at('figcaption').text).to eq('spaced')
    end
  end

  describe 'left alone' do
    it 'inline images' do
      doc = render(%(Look at ![cat](cat.png "Cat") here.\n))
      expect(doc.at('figure')).to be_nil
      expect(doc.at('p img')['title']).to eq('Cat')
    end

    it 'untitled images' do
      expect(render("![cat](cat.png)\n").at('figure')).to be_nil
    end

    it 'images with a blank title' do
      expect(render(%(![cat](cat.png "  ")\n)).at('figure')).to be_nil
    end

    it 'several images in one paragraph' do
      doc = render(%(![a](a.png "A") ![b](b.png "B")\n))
      expect(doc.at('figure')).to be_nil
      expect(doc.css('p img').size).to eq(2)
    end

    it 'a link holding text besides the image' do
      expect(render(%([![a](a.png "A") more](/x)\n)).at('figure')).to be_nil
    end

    it 'images outside paragraphs' do
      doc = process_html(processor, '<div><img src="a.png" title="A"></div>')
      expect(doc.at('figure')).to be_nil
    end

    it 'emoji images' do
      emoji = '<img class="emoji" title=":smile:" alt=":smile:" raw="😄" src="smile.png">'
      doc = process_html(processor, "<p>#{emoji}</p>")
      expect(doc.at('figure')).to be_nil
      expect(doc.at('p img.emoji')['title']).to eq(':smile:')
    end

    it 'pages without titled images, untouched' do
      expect(processor.html_may_apply?('<p><img src="a.png" alt="a"></p>')).to be(false)
      expect(processor.html_may_apply?('<p title="x">text</p>')).to be(false)
      expect(processor.html_may_apply?('<p><img src="a.png" title="A"></p>')).to be(true)
    end
  end

  describe 'options' do
    it 'keeps the title with keep_title' do
      using = build_processor(described_class, 'keep_title' => true)
      expect(figure(%(![cat](cat.png "Cat")\n), using: using).at('img')['title']).to eq('Cat')
    end

    it 'uses the configured class' do
      using = build_processor(described_class, 'class' => 'captioned')
      expect(figure(%(![cat](cat.png "Cat")\n), using: using)['class']).to eq('captioned')
    end

    it 'adds no class when the class is empty' do
      using = build_processor(described_class, 'class' => '')
      expect(figure(%(![cat](cat.png "Cat")\n), using: using)['class']).to be_nil
    end

    it 'adds no stylesheet by default' do
      doc = render(%(![cat](cat.png "Cat")\n))
      expect(doc.at("style[data-spaceship='figure']")).to be_nil
    end

    it 'adds a stylesheet before the site styles with css' do
      using = build_processor(described_class, 'css' => true)
      html = markdown_to_html(%(![cat](cat.png "Cat")\n))
      doc = process_html(using, html, head: '<link rel="stylesheet" href="site.css">')
      style = doc.at("head style[data-spaceship='figure']")
      expect(style.text).to include('figure.figure')
      expect(style.next_element.name).to eq('link')
    end
  end
end
