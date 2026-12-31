# frozen_string_literal: true

require 'json'
require 'open3'

RSpec.describe 'code block titles in a site' do
  include SiteHelpers

  after(:all) { Jekyll::Spaceship::Manager.class_variable_set(:@@_processors, []) }

  CODE_TITLE_PAGE = <<~MD
    ---
    layout: default
    ---
    | a | b |
    |---|---|
    | 1 | $x^2$ |

    ```yaml title="_config.yml"
    plugins: [jekyll-spaceship]
    ```

    ```ruby
    puts 1
    ```
  MD

  it 'adds the title bar with the default processors' do
    built = build_site({ 'index.md' => CODE_TITLE_PAGE, 'plain.md' => "---\nlayout: default\n---\n```ruby\nputs 1\n```\n" })
    doc = built.html('index.html')
    expect(doc.at('.code-block > .code-title').text).to eq('_config.yml')
    expect(doc.at('.code-block > .language-yaml').text).to eq("plugins: [jekyll-spaceship]\n")
    expect(doc.css('.code-block').size).to eq(1)
    expect(doc.css('head style[data-spaceship="code"]').size).to eq(1)
    expect(built.output('index.html')).not_to include('data-spaceship-code-title')
    # other processors still run on the page
    expect(doc.at('table td').text).to eq('1')
    expect(doc.at('script[src*="mathjax"]')).not_to be_nil

    plain = built.output('plain.html')
    expect(plain).to include('<div class="language-ruby highlighter-rouge"><div class="highlight">')
    expect(plain).not_to include('code-title')
  ensure
    built&.cleanup
  end

  it 'leaves pages without titles unparsed' do
    allow(Jekyll::Spaceship::Html).to receive(:parse).and_call_original
    built = build_site({ 'plain.md' => "---\nlayout: default\n---\n```ruby\nputs 1\n```\n" })
    expect(Jekyll::Spaceship::Html).not_to have_received(:parse)
  ensure
    built&.cleanup
  end

  it 'keeps the title plain text, whatever the other processors read' do
    title = 'a :smile: $x$ ==b== \\(y\\) c'
    built = build_site({ 'index.md' => "---\nlayout: default\n---\n```txt title=\"#{title}\"\nq\n```\n" })
    doc = built.html('index.html')
    caption = doc.at('figure.code-block > figcaption.code-title')
    expect(caption.text).to eq(title)
    expect(caption.element_children).to be_empty
    expect(doc.at('script[src*="mathjax"]')).to be_nil
  ensure
    built&.cleanup
  end

  it 'reads titles in a whole site as Kramdown reads fences' do
    page = <<~MD
      ---
      layout: default
      ---
      - item

        ```ruby title="list.rb"
        1
        ```

      > ```ruby title="quote.rb"
      > 2
      > ```

      ```ruby title="more.rb" linenos
      3
      ```

      <details>

      ```ruby title="raw.rb"
      4
      ```

      </details>

      <!--
      ```ruby title="comment.rb"
      5
      ```
      -->

      <div markdown="1">

      ~~~ruby title="block.rb"
      6
      ~~~

      </div>

      ```ruby title=""
      7
      ```

      ```js
      8
      ```
    MD
    built = build_site({ 'index.md' => page })
    doc = built.html('index.html')
    expect(doc.css('figure.code-block > figcaption.code-title').map(&:text)).to eq(%w[list.rb quote.rb block.rb])
    expect(doc.css('figure.code-block code').map(&:text)).to eq(%W[1\n 2\n 6\n])
    expect(doc.at('li figure.code-block')).not_to be_nil
    expect(doc.at('blockquote figure.code-block')).not_to be_nil
    expect(doc.css('div.highlighter-rouge').map { |n| n.text.strip }).to include('7', '8')
    expect(built.output('index.html')).not_to include('data-spaceship-code-title')
  ensure
    built&.cleanup
  end

  describe 'on diagram fences' do
    def diagrams(markdown)
      built = build_site({ 'index.md' => "---\nlayout: default\n---\n#{markdown}" })
      built.html('index.html').css('img.mermaid, img.plantuml').map { |img| img['src'] }
    ensure
      built&.cleanup
    end

    it 'leaves the title out of the diagram source, with a warning' do
      fences = "```mermaid!\ngraph TD; A-->B\n```\n\n```plantuml!\nA -> B\n```\n"
      titled = fences.sub('mermaid!', 'mermaid! title="flow"').sub('plantuml!', 'plantuml! title="seq"')
      plain = diagrams(fences)
      log = logged { expect(diagrams(titled)).to eq(plain) }
      expect(plain.size).to eq(2)
      expect(log.scan('title is not supported on diagram fences').size).to eq(2)
    end

    it 'titles the fence as code on a page without the diagram processor' do
      page = "---\nlayout: default\njekyll-spaceship:\n  processors: [code-processor]\n---\n" \
             "```mermaid! title=\"flow\"\ngraph TD; A-->B\n```\n"
      built = build_site({ 'index.md' => page })
      doc = built.html('index.html')
      expect([doc.at('.code-block > .code-title')&.text, doc.at('img.mermaid')]).to eq(['flow', nil])
    ensure
      built&.cleanup
    end
  end

  describe 'in the content other plugins read' do
    POST = "---\ntitle: Post\n---\n```ruby title=\"app.rb\"\nputs 1\n```\n"

    def titles(html)
      fragment = Nokogiri::HTML5.fragment(html)
      expect(html).not_to include('data-spaceship-code-title')
      fragment.css('figure.code-block > figcaption.code-title').map(&:text)
    end

    it "is in a document's content once converted, as jekyll-feed reads it" do
      built = build_site({ '_posts/2024-01-01-post.md' => POST })
      expect(titles(built.site.posts.docs.first.content)).to eq(['app.rb'])
    ensure
      built&.cleanup
    end

    it 'is in jsonify output' do
      built = build_site({ '_posts/2024-01-01-post.md' => POST,
                           'posts.json' => "---\n---\n{{ site.posts | jsonify }}" })
      expect(titles(JSON.parse(built.output('posts.json')).first['content'])).to eq(['app.rb'])
    ensure
      built&.cleanup
    end

    it 'is in the feed jekyll-feed writes' do
      script = <<~RUBY
        require 'jekyll'
        require 'jekyll-feed'
        require 'jekyll-spaceship'
        require 'tmpdir'
        Dir.mktmpdir do |dir|
          Dir.mkdir(File.join(dir, '_posts'))
          File.write(File.join(dir, '_posts', '2024-01-01-post.md'), #{POST.inspect})
          site = Jekyll::Site.new(Jekyll.configuration('source' => dir, 'destination' => File.join(dir, '_site'),
            'url' => 'https://example.com', 'quiet' => true))
          site.process
          print File.read(File.join(dir, '_site', 'feed.xml'))
        end
      RUBY
      out, err, status = Open3.capture3('ruby', '-e', script)
      expect(status).to be_success, err
      feed = Nokogiri::XML(out)
      feed.remove_namespaces!
      expect(titles(feed.at('//entry/content').text)).to eq(['app.rb'])
    end
  end

  it 'is turned off by leaving it out of the processors' do
    built = build_site(
      { 'index.md' => CODE_TITLE_PAGE },
      config: { 'jekyll-spaceship' => { 'processors' => ['table-processor'] } }
    )
    expect(built.html('index.html').at('.code-title')).to be_nil
  ensure
    built&.cleanup
  end
end
