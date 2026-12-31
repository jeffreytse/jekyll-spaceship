# frozen_string_literal: true

# #29: choosing the processors of a page in its front matter
RSpec.describe 'processors chosen in front matter' do
  include SiteHelpers

  BODY = "Hi :smile:\n\n| a | b |\n|---|---|\n| :  merged  : ||\n"

  def page(front_matter = '')
    "---\nlayout: default\n#{front_matter}---\n#{BODY}"
  end

  def processed(file)
    html = @built.html(file)
    { emoji: !html.at('span.emoji').nil?, table: html.at('td')['colspan'] == '2' }
  end

  # Jekyll keeps its caches across in-process rebuilds
  before do
    allow(Jekyll::Cache).to receive(:clear_if_config_changed) if defined?(Jekyll::Cache)
  end

  after { @built&.cleanup }
  after(:all) { Jekyll::Spaceship::Manager.class_variable_set(:@@_processors, []) }

  it 'runs every processor by default' do
    @built = build_site({ 'page.md' => page })
    expect(processed('page.html')).to eq(emoji: true, table: true)
  end

  it 'runs none on a page with jekyll-spaceship: false' do
    @built = build_site({ 'off.md' => page("jekyll-spaceship: false\n"), 'on.md' => page })
    expect(processed('off.html')).to eq(emoji: false, table: false)
    expect(processed('on.html')).to eq(emoji: true, table: true)
  end

  it 'runs only the processors listed for the page' do
    @built = build_site(
      {
        'full.md' => page("jekyll-spaceship:\n  processors: [table-processor]\n"),
        'short.md' => page("jekyll-spaceship:\n  processors: [emoji]\n")
      }
    )
    expect(processed('full.html')).to eq(emoji: false, table: true)
    expect(processed('short.html')).to eq(emoji: true, table: false)
  end

  it 'works in posts and collection documents' do
    @built = build_site(
      {
        '_posts/2024-01-01-post.md' => page("jekyll-spaceship: false\n"),
        '_notes/note.md' => page("jekyll-spaceship:\n  processors: [emoji]\n")
      },
      config: { 'collections' => { 'notes' => { 'output' => true } } }
    )
    expect(processed('2024/01/01/post.html')).to eq(emoji: false, table: false)
    expect(processed('notes/note.html')).to eq(emoji: true, table: false)
  end

  it 'does not reuse a cached result once the choice changes' do
    @built = build_site({ 'page.md' => page })
    File.write(File.join(@built.dir, 'page.md'), page("jekyll-spaceship: false\n"))
    @built.site.process
    expect(processed('page.html')).to eq(emoji: false, table: false)
  end
end
