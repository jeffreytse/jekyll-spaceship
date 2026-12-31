# frozen_string_literal: true

require 'nokogiri'

# The polyfill in a real build: pages, the feed and the build cache
RSpec.describe 'polyfill in a site build' do
  include SiteHelpers

  def body
    <<~MD
      \\1. Escaped number.

      A ==highlight==, an escaped \\== sign, $a==b$ math and C:\\dir\\2.txt.

      ![alt \\== x](/img.png)

      ~~~
      \\1. code \\== as written
      ~~~
    MD
  end

  def build(processors)
    config = {
      'url' => 'https://example.com',
      'jekyll-spaceship' => { 'processors' => processors }
    }
    @built = build_site(
      {
        'index.md' => "---\nlayout: default\n---\n#{body}",
        '_posts/2024-01-01-post.md' => "---\ntitle: Post\nlayout: default\n---\n#{body}"
      },
      config: config
    )
  end

  after { @built&.cleanup }

  def check(html)
    text = html.text
    expect(html.css('mark').map(&:text)).to eq(['highlight'])
    expect(text).to include('1. Escaped number.', 'an escaped == sign', '$a==b$ math', 'C:\\dir\\2.txt')
    expect(html.at('img')['alt']).to eq('alt == x')
    expect(html.at('pre, code').text).to include('\\1. code \\== as written')
    expect(html.to_html).not_to include("\u2063", '&#8291;')
  end

  it 'renders a page' do
    build(['polyfill-processor'])
    check(@built.html('index.html'))
  end

  it 'gives the feed the same content' do
    build(['feed-processor', 'polyfill-processor'])
    feed = Nokogiri::XML(@built.output('feed.xml')) { |config| config.strict }
    feed.remove_namespaces!
    check(Nokogiri::HTML5.fragment(feed.at('//entry/content').text))
    expect(feed.to_xml).not_to include("\u2063", '&#8291;')
  end

  it 'gives the same output when built again from the cache' do
    allow(Jekyll::Cache).to receive(:clear_if_config_changed) if defined?(Jekyll::Cache)
    build(['polyfill-processor'])
    first = @built.output('index.html')
    @built.site.process
    expect(@built.output('index.html')).to eq(first)
    check(@built.html('index.html'))
  end
end
