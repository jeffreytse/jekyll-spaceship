# frozen_string_literal: true

RSpec.describe Jekyll::Spaceship::CodeProcessor do
  subject(:processor) { build_processor(described_class) }

  def render(markdown, using: processor)
    render_markdown(using, markdown)
  end

  def blocks(markdown, using: processor)
    render(markdown, using: using).css('.code-block')
  end

  def title_of(markdown, using: processor)
    render(markdown, using: using).at('.code-block > .code-title')&.text
  end

  describe 'fences with a title' do
    it 'shows the title of a backtick fence above the code' do
      block = blocks("```yaml title=\"_config.yml\"\nplugins: [x]\n```\n").first
      expect(block.name).to eq('figure')
      title, code = block.element_children
      expect(title.to_html).to eq('<figcaption class="code-title">_config.yml</figcaption>')
      expect(code['class']).to eq('language-yaml highlighter-rouge')
      expect(code.text).to eq("plugins: [x]\n")
    end

    it 'reads a tilde fence' do
      expect(title_of("~~~ruby title=\"app.rb\"\nputs 1\n~~~\n")).to eq('app.rb')
    end

    it 'reads single quotes' do
      expect(title_of("```ruby title='app.rb'\nputs 1\n```\n")).to eq('app.rb')
    end

    it 'keeps the language for highlighting' do
      block = blocks("```ruby title=\"app.rb\"\nputs 1\n```\n").first
      expect(block.at('.language-ruby .highlight code span')).not_to be_nil
    end

    it 'reads a title without a language' do
      block = blocks("``` title=\"notes.txt\"\nplain\n```\n").first
      expect(block.at('.code-title').text).to eq('notes.txt')
      expect(block.at('code').text).to eq("plain\n")
    end

    it 'reads a title right after the fence' do
      expect(title_of("```title=\"notes.txt\"\nplain\n```\n")).to eq('notes.txt')
    end

    it 'keeps spaces and quotes of the other kind in the title' do
      expect(title_of("```sh title='say \"hi\" now'\necho\n```\n")).to eq('say "hi" now')
    end

    it 'escapes the title' do
      doc = render("```html title=\"<b>a & b</b>\"\n<p></p>\n```\n")
      expect(doc.at('.code-title').text).to eq('<b>a & b</b>')
      expect(doc.at('.code-title b')).to be_nil
    end

    it 'keeps characters other processors would read' do
      text = 'a $x$ :smile: {{ y }} | {: z} %41 + _b_'
      expect(title_of("```txt title=\"#{text}\"\nq\n```\n")).to eq(text)
    end

    it 'handles several blocks in order' do
      md = "```ruby title=\"a.rb\"\n1\n```\n\ntext\n\n```ruby\n2\n```\n\n~~~js title=\"b.js\"\n3\n~~~\n"
      doc = render(md)
      expect(doc.css('.code-title').map(&:text)).to eq(%w[a.rb b.js])
      expect(doc.css('.code-block code').map(&:text)).to eq(%W[1\n 3\n])
      expect(doc.css('div.highlighter-rouge').size).to eq(3)
    end

    it 'handles a fence right after a paragraph' do
      doc = render("Some text\n```ruby title=\"a.rb\"\n1\n```\nafter\n")
      expect(doc.at('.code-title').text).to eq('a.rb')
      expect(doc.css('p').map(&:text)).to eq(['Some text', 'after'])
    end

    # text, not md: Rouge 3's Markdown lexer (Jekyll 3) fails on Ruby 4
    it 'handles a longer fence and a longer closing fence' do
      expect(title_of("````text title=\"x.md\"\n```\ninner\n```\n`````\n")).to eq('x.md')
    end

    it 'handles fences in list items' do
      doc = render("- item\n\n  ```ruby title=\"a.rb\"\n  1\n  ```\n")
      expect(doc.at('li .code-block .code-title').text).to eq('a.rb')
    end

    it 'handles fences in nested list items' do
      doc = render("- a\n  - b\n\n    ```ruby title=\"a.rb\"\n    1\n    ```\n")
      expect(doc.at('li li .code-block .code-title').text).to eq('a.rb')
    end

    it 'handles fences in blockquotes' do
      doc = render("> ```ruby title=\"a.rb\"\n> 1\n> ```\n")
      expect(doc.at('blockquote .code-block .code-title').text).to eq('a.rb')
    end

    it 'keeps an attribute list after the fence' do
      block = blocks("```ruby title=\"a.rb\"\n1\n```\n{: #code1 .wide}\n").first
      code = block.at('.highlighter-rouge')
      expect([code['id'], code['class']]).to eq(['code1', 'language-ruby wide highlighter-rouge'])
    end

    it 'handles windows line endings' do
      expect(title_of("```ruby title=\"a.rb\"\r\n1\r\n```\r\n")).to eq('a.rb')
    end

    it 'handles a closing fence at the end of the file' do
      expect(title_of("```ruby title=\"a.rb\"\n1\n```")).to eq('a.rb')
    end

    it 'leaves no marker attribute' do
      html = render("```ruby title=\"a.rb\"\n1\n```\n").to_html
      expect(html).not_to include('data-spaceship-code-title')
    end

    it 'wraps a plain pre when highlighting is off' do
      html = "<pre data-spaceship-code-title=\"a.rb\"><code class=\"language-ruby\">1\n</code></pre>"
      block = process_html(processor, html).at('.code-block')
      expect(block.element_children.map(&:name)).to eq(%w[figcaption pre])
      expect(block.at('pre').attributes.keys).to eq([])
    end
  end

  describe 'fences left alone' do
    def unchanged(markdown)
      expect(process_markdown(processor, markdown)).to eq(markdown)
    end

    it 'leaves fences without a title' do
      unchanged("```ruby\nputs 1\n```\n\n~~~\nx\n~~~\n")
    end

    it 'leaves untitled blocks byte for byte' do
      md = "```ruby\nputs 1\n```\n"
      html = html_page(markdown_to_html(md))
      expect(processor.on_handle_html(html)).to eq(html)
    end

    it 'leaves untitled blocks on a page with a titled one' do
      plain = markdown_to_html("```ruby\nputs 1\n```\n").strip
      doc = render("```ruby title=\"a.rb\"\n1\n```\n\n```ruby\nputs 1\n```\n")
      expect(doc.at('body').inner_html).to include(plain)
    end

    it 'leaves a title example inside another fence' do
      unchanged("````markdown\n```yaml title=\"_config.yml\"\nx: 1\n```\n````\n")
    end

    it 'leaves a title example inside a tilde fence' do
      unchanged("~~~\n```yaml title=\"a\"\nx\n```\n~~~\n")
    end

    it 'leaves indented code' do
      unchanged("Text\n\n    ```yaml title=\"a\"\n    x\n    ```\n")
    end

    it 'leaves a fence that is never closed' do
      unchanged("```yaml title=\"a\"\nx: 1\n")
    end

    it 'leaves title text that is not on a fence line' do
      unchanged("Use title=\"x\" in `code title=\"y\"`.\n")
    end

    it 'leaves a backtick fence whose info has a backtick' do
      unchanged("```a` title=\"x\"\ny\n```\n")
    end

    it 'leaves other attributes that end in title' do
      unchanged("```yaml subtitle=\"x\"\ny\n```\n")
    end
  end

  # Kramdown reads a fence only when its info string is one word: a fence
  # line with more is text, and so is the code after it
  describe 'fence lines Kramdown does not read as a fence' do
    def unchanged(markdown)
      expect(process_markdown(processor, markdown)).to eq(markdown)
    end

    def untitled(markdown)
      unchanged(markdown)
      html = render(markdown).to_html
      expect(html).not_to include('code-title')
      expect(html).not_to include('data-spaceship-code-title')
    end

    it 'leaves a fence with more words after the title' do
      untitled("```ruby title=\"a.rb\" linenos\n1\n```\n")
    end

    it 'leaves a fence with more words before the title' do
      untitled("```ruby {1,3} title=\"a.rb\"\n1\n```\n")
    end

    it 'leaves a fence with a second title' do
      untitled("```ruby title=\"a.rb\" title=\"b.rb\"\n1\n```\n")
      untitled("``` title=\"a.rb\" title=\"b.rb\"\n1\n```\n")
    end

    it 'leaves an unquoted title' do
      untitled("```ruby title=a.rb\n1\n```\n")
    end

    it 'leaves the next code block as it is' do
      md = "```ruby title=\"a.rb\" linenos\n1\n```\n\ntext\n\n```js\n2\n```\n"
      unchanged(md)
      expect(render(md).to_html).not_to include('data-spaceship-code-title')
    end

    it 'leaves a title on a fence that a fence line before it opened' do
      # Kramdown reads the second ``` as the start of a block running to
      # the last line, so the titled line is code
      unchanged("```ruby linenos\nx\n```\n\n```ruby title=\"a.rb\"\n1\n```\n")
    end

    it 'leaves a fence that is closed by nothing Kramdown reads as a closing fence' do
      unchanged("```ruby title=\"a.rb\"\n1\n``` x\n")
    end

    it 'takes an empty title out and adds no title bar' do
      ['title=""', "title=''", 'title="  "'].each do |empty|
        expect(process_markdown(processor, "```ruby #{empty}\n1\n```\n")).to eq("```ruby\n1\n```\n")
      end
      doc = render("```ruby title=\"\"\n1\n```\n")
      expect([doc.at('.code-title'), doc.at('.language-ruby code').text]).to eq([nil, "1\n"])
    end

    it 'takes an empty title out of a fence with no language' do
      expect(process_markdown(processor, "``` title=\"\"\n1\n```\n")).to eq("```\n1\n```\n")
    end
  end

  describe 'fences in html' do
    def unchanged(markdown)
      expect(process_markdown(processor, markdown)).to eq(markdown)
    end

    it 'leaves fences in an html block Kramdown keeps as it is' do
      unchanged("<details>\n<summary>More</summary>\n\n```ruby title=\"a.rb\"\n1\n```\n\n</details>\n")
      unchanged("<div markdown=\"0\">\n\n```ruby title=\"a.rb\"\n1\n```\n\n</div>\n")
    end

    it 'reads fences in an html block with markdown="1"' do
      doc = render("<div markdown=\"1\">\n\n```ruby title=\"a.rb\"\n1\n```\n\n</div>\n")
      expect(doc.at('div > .code-block > .code-title').text).to eq('a.rb')
    end

    it 'leaves fences in html comments' do
      unchanged("<!--\n```ruby title=\"a.rb\"\n1\n```\n-->\n")
      md = "<!-- ```ruby title=\"x\" -->\n\n```ruby title=\"a.rb\"\n1\n```\n"
      expect(title_of(md)).to eq('a.rb')
    end

    it 'handles a fence after an html block' do
      md = "<details>\n\n```ruby title=\"x\"\n0\n```\n\n</details>\n\n```ruby title=\"a.rb\"\n1\n```\n"
      doc = render(md)
      expect(doc.css('.code-title').map(&:text)).to eq(['a.rb'])
      expect(doc.at('.code-block code').text).to eq("1\n")
    end

    it 'removes marker text Kramdown left as text' do
      doc = process_html(processor, "<p>{: data-spaceship-code-title=\"a.rb\"}</p>" \
                                    "<p>x {: data-spaceship-code-title=\"b\"}</p>")
      expect(doc.at('body').inner_html).to eq('<p>x </p>')
    end

    it 'keeps marker text in code, and text that only names the attribute' do
      body = "<p>data-spaceship-code-title</p><pre><code>{: data-spaceship-code-title=\"a\"}\n</code></pre>"
      html = html_page(body)
      expect(processor.on_handle_html(html)).to equal(html)
    end
  end

  describe 'styles' do
    it 'adds the default css to the head once' do
      doc = render("```ruby title=\"a\"\n1\n```\n\n```ruby title=\"b\"\n2\n```\n")
      styles = doc.css('head style')
      expect(styles.size).to eq(1)
      expect(styles.first['data-spaceship']).to eq('code')
      expect(styles.first.text).to include('.code-title', 'prefers-color-scheme:dark')
    end

    it 'puts the css before the site stylesheets, so they win' do
      body = markdown_to_html(process_markdown(processor, "```ruby title=\"a\"\n1\n```\n"))
      page = html_page(body, head: '<link rel="stylesheet" href="/site.css">')
      doc = parse_html(processor.on_handle_html(page))
      expect(doc.at('head').element_children.map(&:name)).to eq(%w[title style link])
    end

    it 'adds no css with css: false' do
      doc = render("```ruby title=\"a\"\n1\n```\n", using: build_processor(described_class, 'css' => false))
      expect(doc.at('.code-title')).not_to be_nil
      expect(doc.at('head style')).to be_nil
    end

    it 'adds no css to pages without titles' do
      expect(render("```ruby\n1\n```\n").at('head style')).to be_nil
    end

    it 'uses a configured class' do
      doc = render("```ruby title=\"a\"\n1\n```\n", using: build_processor(described_class, 'class' => 'file-name'))
      expect(doc.at('.code-block > .file-name').text).to eq('a')
      expect(doc.at('head style').text).to include('.file-name')
    end

    it 'documents the hash of its default style for a Content-Security-Policy' do
      style = render("```ruby title=\"a\"\n1\n```\n").at('head style[data-spaceship="code"]').text
      digest = Base64.strict_encode64(Digest::SHA256.digest(style))
      readme = File.read(File.expand_path('../../../README.md', __dir__))
      expect(readme).to include("'sha256-#{digest}'")
    end

    it 'warns once about a class that is not a class name, and uses code-title' do
      ['two words', '1st', '"><b>', ''].each do |name|
        log = logged { @configured = build_processor(described_class, 'class' => name) }
        expect(log.scan('not a valid class name').size).to eq(1), name
        doc = render("```ruby title=\"a\"\n1\n```\n", using: @configured)
        expect(doc.at('.code-block > .code-title').text).to eq('a')
        expect(doc.at('head style').text).to include('.code-title{')
      end
    end

    it 'takes a class name with dashes and underscores' do
      log = logged { @configured = build_processor(described_class, 'class' => '-file_name-2') }
      expect(log).to eq('')
      expect(render("```ruby title=\"a\"\n1\n```\n", using: @configured).at('.-file_name-2').text).to eq('a')
    end
  end

  describe 'skip checks' do
    it 'needs a title attribute in the markdown' do
      expect(processor.markdown_may_apply?("```ruby\n1\n```\n")).to be(false)
      expect(processor.markdown_may_apply?("```ruby title=\"a\"\n1\n```\n")).to be(true)
    end

    it 'needs the marker in the html' do
      expect(processor.html_may_apply?('<pre><code>1</code></pre>')).to be(false)
      expect(processor.html_may_apply?('<pre data-spaceship-code-title="a"></pre>')).to be(true)
    end

    it 'marks the page as handled only when a title was added' do
      render("```ruby\n1\n```\n")
      expect(processor.handled).to be(false)
      render("```ruby title=\"a\"\n1\n```\n")
      expect(processor.handled).to be(true)
    end
  end

  describe 'with other processors' do
    it 'leaves tables and math for their processors' do
      md = "| a | b |\n|---|---|\n| 1 | $x$ |\n\n```ruby title=\"a.rb\"\n1\n```\n"
      expect(process_markdown(processor, md)).to start_with("| a | b |\n|---|---|\n| 1 | $x$ |\n\n```ruby\n")
    end
  end
end
