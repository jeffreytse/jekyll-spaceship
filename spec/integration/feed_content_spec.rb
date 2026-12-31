# frozen_string_literal: true

require 'base64'
require 'nokogiri'
require 'zlib'

# Feed-safe content (README: "Feed-safe content"): what the processors put
# in a page for browsers becomes what a feed reader, which runs no script
# and drops styles, can show.
RSpec.describe 'feed content (feed-processor)' do
  include SiteHelpers

  def build(files, processors: [], options: nil, config: {}, sections: {})
    spaceship = { 'processors' => ['feed-processor'] + processors }.merge(sections)
    spaceship['feed-processor'] = options if options
    config = { 'url' => 'https://example.com' }.merge(config).merge('jekyll-spaceship' => spaceship)
    @built = build_site(files, config: config)
  end

  after { @built&.cleanup }

  def post(body, front = {})
    # in a layout: some processors only handle whole pages
    yaml = { 'title' => 'Post', 'layout' => 'default' }.merge(front).map { |k, v| "#{k}: #{v}" }.join("\n")
    { '_posts/2024-01-01-post.md' => "---\n#{yaml}\n---\n#{body}" }
  end

  # the entry's content, parsed: the feed is parsed strictly first
  def content(path = 'feed.xml')
    doc = Nokogiri::XML(@built.output(path)) { |config| config.strict }
    doc.remove_namespaces!
    Nokogiri::HTML5.fragment(doc.at('//entry/content').text)
  end

  URL = 'https://example.com/2024/01/01/post.html'

  describe 'any content' do
    it 'removes scripts, styles and event handlers, and keeps what noscript holds' do
      build(post(<<~HTML))
        <p onclick="x()">Text</p>
        <script>alert(1)</script>
        <style>p { color: red }</style>
        <noscript><p>Without script</p></noscript>
        <link rel="stylesheet" href="/a.css">
      HTML
      html = content
      expect(html.css('script, style, link, noscript')).to be_empty
      expect(html.at('p')['onclick']).to be_nil
      expect(html.text).to include('Text', 'Without script')
    end

    it 'makes relative href, src, srcset and poster absolute, against the entry URL' do
      build(post(<<~HTML))
        <a href="/about/">a</a> <a href="next.html">b</a> <a href="#part">c</a> <a href="mailto:x@example.com">d</a>
        <a href="https://example.org/">e</a> <a href="//cdn.example.com/x">f</a>
        <img src="img.png" srcset="/a.png 1x, b.png 2x" alt="">
        <video poster="/poster.jpg" src="/v.mp4"></video>
      HTML
      html = content
      expect(html.css('a').map { |a| a['href'] }).to eq(
        ['https://example.com/about/', 'https://example.com/2024/01/01/next.html', "#{URL}#part",
         'mailto:x@example.com', 'https://example.org/', 'https://cdn.example.com/x']
      )
      expect(html.at('img')['src']).to eq('https://example.com/2024/01/01/img.png')
      expect(html.at('img')['srcset']).to eq('https://example.com/a.png 1x, https://example.com/2024/01/01/b.png 2x')
      expect(%w[poster src].map { |name| html.at('video')[name] }).to eq(%w[https://example.com/poster.jpg https://example.com/v.mp4])
    end

    it 'leaves plain content as it is, URLs apart' do
      build(post("A *plain* post, with `code` & a [link](https://example.org/).\n\n- one\n- two\n"))
      expect(content.to_html).to eq(
        Nokogiri::HTML5.fragment("<p>A <em>plain</em> post, with <code class=\"language-plaintext highlighter-rouge\">" \
                                 "code</code> &amp; a <a href=\"https://example.org/\">link</a>.</p>\n\n" \
                                 "<ul>\n  <li>one</li>\n  <li>two</li>\n</ul>").to_html
      )
    end

    it 'with safe: false, is the content as jekyll-feed lists it' do
      build(post("<script>x()</script>\n\n[a](/about/)\n"), options: { 'safe' => false })
      expect(content.at('script')).not_to be_nil
      expect(content.at('a')['href']).to eq('/about/')
    end

    it 'converts markdown blocks, as the page does' do
      build(post(%(<script type="text/markdown">\n**bold**\n</script>\n)))
      expect(content.at('strong')&.text).to eq('bold')
    end

    it 'escapes the end of CDATA' do
      build(post("`a]]>b`\n"))
      expect(content.text).to include('a]]>b')
    end
  end

  describe 'what processors render' do
    it 'turns emoji images into their characters, with escaped shortcodes as text' do
      build(post("Hi :smile: and \\:tada:\n"), processors: %w[emoji-processor],
                                               sections: { 'emoji-processor' => { 'format' => 'image' } })
      expect([content.at('img'), content.text.strip]).to eq([nil, 'Hi 😄 and :tada:'])
    end

    it 'keeps emoji characters' do
      build(post("Hi :smile:\n"), processors: %w[emoji-processor])
      expect(content.at('span.emoji').text).to eq('😄')
    end

    it 'keeps diagrams rendered as images, and links to the entry for inline ones' do
      build(post(<<~MARKDOWN), processors: %w[mermaid-processor plantuml-processor kroki-processor])
        ```mermaid!
        graph TD; A-->B
        ```

        ```plantuml!
        A -> B
        ```

        ```graphviz
        digraph { a -> b }
        ```

        <svg class="mermaid" viewBox="0 0 1 1"><style>x{}</style><g></g></svg>
      MARKDOWN
      html = content
      expect(html.css('img').map { |img| img['class'] }).to eq(%w[mermaid plantuml kroki])
      expect(html.css('img').map { |img| img['src'] }).to all(start_with('https://'))
      expect(html.at('svg')).to be_nil
      expect(html.css('a').map { |a| [a['href'], a.text] }).to eq([[URL, 'View the diagram']])
    end

    it "keeps a diagram image's text alternative" do
      build(post(<<~MARKDOWN), processors: %w[plantuml-processor])
        ```plantuml!
        title Checkout
        A -> B
        ```

        Inline code: `@startuml` and `@enduml`.
      MARKDOWN
      html = content
      expect(html.css('img').map { |img| img['alt'] }).to eq(['Checkout'])
      expect(html.at('code').text).to eq('@startuml')
    end

    it "keeps a quoted Mermaid diagram's image, its text alternative and the code around it" do
      build(post(<<~MARKDOWN), processors: %w[mermaid-processor])
        > ```mermaid!
        > graph TD
        >   accTitle: Login flow
        >   A-->B
        > ```

        Inline code: ```mermaid! x``` stays.
      MARKDOWN
      html = content
      expect(html.css('blockquote img').map { |img| [img['class'], img['alt']] }).to eq([['mermaid', 'Login flow']])
      expect(html.at('blockquote img')['src']).to start_with('https://mermaid.ink/svg/pako:')
      expect(html.at('code').text).to eq('mermaid! x')
    end

    it 'links to the entry for a Mermaid diagram inlined as svg' do
      code = { 'code' => 'graph TD; A-->B', 'mermaid' => { 'theme' => 'default' } }.to_json
      url = "https://mermaid.ink/svg/pako:#{Base64.urlsafe_encode64(Zlib::Deflate.deflate(code, Zlib::BEST_COMPRESSION), padding: false)}"
      stub_http(url, body: '<svg id="mermaid-svg"><style>#mermaid-svg{}</style><g></g></svg>', content_type: 'image/svg+xml')
      build(post("```mermaid!\ngraph TD; A-->B\n```\n"), processors: %w[mermaid-processor],
                                                         sections: { 'mermaid-processor' => { 'mode' => 'pre-fetch' } })
      html = content
      expect(html.at('svg')).to be_nil
      expect(html.css('a').map { |a| [a['href'], a.text] }).to eq([[URL, 'View the diagram']])
    end

    it 'links to the entry for a PlantUML diagram inlined as svg' do
      body = "```plantuml!\nA -> B\n```\n"
      stub_http('https://www.plantuml.com/plantuml/svg/SoWkIImgAStDuN9KqBLJSE9oICrB0N81',
                body: '<svg class="x"><g></g></svg>', content_type: 'image/svg+xml')
      build(post(body), processors: %w[plantuml-processor], sections: { 'plantuml-processor' => { 'mode' => 'pre-fetch' } })
      html = content
      expect(html.at('svg')).to be_nil
      expect(html.css('a').map { |a| [a['href'], a.text] }).to eq([[URL, 'View the diagram']])
    end

    it 'keeps math as its TeX source, and MathML as it is' do
      build(post("Inline $$a^2$$ and\n\n$$\nb^2\n$$\n\n<math><mi>c</mi></math>\n"),
            processors: %w[mathjax-processor])
      html = content
      expect(html.text).to include('a^2', 'b^2')
      expect(html.at('math')).not_to be_nil
      expect(html.css('script')).to be_empty
    end

    it 'keeps what the markdown stage left for the html stage: table attribute references' do
      build(post(%({:hello: .cls1 title="hi"}\n\n| x {: hello} | y |\n|---|---|\n| 1 | 2 |\n)),
            processors: %w[table-processor])
      expect(content.at('th, td')['class']).to eq('cls1')
    end

    it 'handles markdown tables, without the marker the markdown stage adds' do
      build(post("| a | b |\n|---|---|\n| 1 ||\n\n<table><tr><td>x ||</td></tr></table>\n"),
            processors: %w[table-processor])
      html = content
      expect(html.css('td[colspan]').map(&:text)).to eq(['1'])
      expect(html.to_html).not_to include('data-spaceship-table')
    end

    it 'turns math scripts into their TeX source' do
      build(post(%(<p><script type="math/tex">a^2</script> and <script type="math/tex; mode=display">b^2</script></p>\n)),
            processors: %w[mathjax-processor])
      expect(content.at('p').text).to eq('\\(a^2\\) and \\[b^2\\]')
    end

    # feed readers run no MathJax to turn \$ into a dollar sign
    it 'writes a dollar sign for \\$, outside math and code' do
      build(post("Price \\$5 for $x \\$ y$ and `\\$6`.\n"), processors: %w[mathjax-processor])
      paragraph = content.at('p')
      expect(paragraph.text).to eq('Price $5 for $x \\$ y$ and \\$6.')
      expect(paragraph.at('code').text).to eq('\\$6')
    end

    it 'expands tabs into headed sections' do
      build(post(<<~MARKDOWN), processors: %w[tabs-processor])
        === "Ruby"

            Ruby code.

        === "Go"

            Go code.
      MARKDOWN
      html = content
      expect(html.css('input, label')).to be_empty
      expect(html.css('h4').map(&:text)).to eq(%w[Ruby Go])
      expect(html.css('p').map(&:text)).to eq(['Ruby code.', 'Go code.'])
      expect(html.at('h4 + p').text).to eq('Ruby code.')
    end

    it 'turns maps and 3D models into links to the entry' do
      build(post(<<~MARKDOWN), processors: %w[geo-processor])
        ```geojson
        { "type": "Point", "coordinates": [0, 0] }
        ```

        ```stl
        solid a
        facet normal 0 0 0
        outer loop
        vertex 0 0 0
        vertex 1 0 0
        vertex 0 1 0
        endloop
        endfacet
        endsolid a
        ```
      MARKDOWN
      html = content
      expect(html.css('.geo-map, .stl-model, script, style, link')).to be_empty
      expect(html.css('a').map { |a| [a['href'], a.text] }).to eq([[URL, 'View the map'], [URL, 'View the 3D model']])
    end

    it 'keeps an alert, its title as bold text' do
      build(post("> [!WARNING]\n> Careful.\n\n> [!NOTE] Custom *title*\n> Body.\n"), processors: %w[alert-processor])
      quotes = content.css('blockquote')
      expect(quotes.map { |q| q.at('p > strong')&.text }).to eq(['Warning', 'Custom title'])
      expect(quotes.map { |q| q.css('p').last.text }).to eq(%w[Careful. Body.])
      expect(content.css('svg')).to be_empty
    end

    it 'turns embedded players into links, and keeps audio and video' do
      build(post(<<~MARKDOWN), processors: %w[media-processor])
        ![youtube](https://www.youtube.com/watch?v=XA2WjJbmmoM "A talk")

        ![video](/assets/clip.mp4)

        ![gist](https://gist.github.com/someone/0123456789abcdef0123456789abcdef)
      MARKDOWN
      html = content
      expect(html.css('iframe, script, noscript')).to be_empty
      expect(html.css('p > a').map { |a| [a['href'], a.text] }).to eq([
        ['https://www.youtube.com/watch?v=XA2WjJbmmoM', 'A talk'],
        ['https://gist.github.com/someone/0123456789abcdef0123456789abcdef', 'gist']
      ])
      expect(html.at('video source')['src']).to eq('https://example.com/assets/clip.mp4')
    end

    it 'turns players with their own id and class, and facades, into links' do
      build(post(<<~MARKDOWN), processors: %w[media-processor], sections: { 'media-processor' => { 'facade' => true } })
        ![talk](https://www.youtube.com/watch?v=XA2WjJbmmoM)

        ![clip](https://vimeo.com/263856289?id=v&class=player)
      MARKDOWN
      html = content
      expect(html.css('iframe, button, template, img')).to be_empty
      expect(html.css('p > a').map { |a| [a['href'], a.text] }).to eq([
        ['https://www.youtube.com/watch?v=XA2WjJbmmoM', 'talk'],
        ['https://vimeo.com/263856289?id=v&class=player', 'clip']
      ])
    end

    it 'drops heading anchors, and keeps code titles as text' do
      build(post("## Part\n\n```ruby title=\"app.rb\"\nputs 1\n```\n"), processors: %w[anchor-processor code-processor])
      html = content
      expect(html.at('h2').text).to eq('Part')
      expect(html.at('strong').text).to eq('app.rb')
      expect(html.at('pre').text).to include('puts 1')
    end
  end

  it 'makes the content safe once per build for a document in several feeds' do
    build(post("Body.\n", 'tags' => '[a]', 'categories' => '[b]'),
          config: { 'feed' => { 'categories' => ['b'], 'tags' => true } })
    expect(%w[feed.xml feed/b.xml feed/by_tag/a.xml].map { |path| content(path).text }.uniq).to eq(['Body.'])
  end
end
