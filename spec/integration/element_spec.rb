# frozen_string_literal: true

require 'nokogiri'

# The element processor in a real build: rules are checked when the site is
# set up, and apply to everything rendered, feed entries included.
RSpec.describe 'element-processor in a site build' do
  include SiteHelpers

  def build(css, files)
    spaceship = { 'processors' => ['element-processor', 'feed-processor'], 'element-processor' => { 'css' => css } }
    @built = build_site(files, config: { 'url' => 'https://example.com', 'jekyll-spaceship' => spaceship })
  end

  after { @built&.cleanup }

  let(:post) { { '_posts/2024-01-01-post.md' => "---\ntitle: Post\nlayout: default\n---\n<p class=\"note\">Text</p>\n" } }

  it 'applies the rules to feed entries' do
    build([{ 'p.note' => { 'props' => { 'title' => 'noted' } } }], post)
    doc = Nokogiri::XML(@built.output('feed.xml'))
    doc.remove_namespaces!
    entry = Nokogiri::HTML5.fragment(doc.at('//entry/content').text)
    expect(entry.at('p.note')['title']).to eq('noted')
  end

  it 'stops the build on an invalid selector, naming the rule' do
    expect { build([{ 'p' => {} }, { 'div[' => '<b>x</b>' }], post) }
      .to raise_error(Jekyll::Spaceship::ProcessorError, /ElementProcessor: css rule 2 \("div\["\): invalid selector/)
  end

  it 'builds with a rule that has no value, warning once' do
    warnings = logged { build(['p', { 'p.note' => { 'props' => { 'title' => 'noted' } } }], post) }
    expect(warnings.scan(/css rule 1 \("p"\): no value/).size).to eq(1)
    expect(Nokogiri::HTML5(@built.output('2024/01/01/post.html')).at('p.note')['title']).to eq('noted')
  end
end
