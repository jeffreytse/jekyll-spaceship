# frozen_string_literal: true

require 'json'
require 'open3'

# The script of {% pagination style: more %} in a real browser: headless
# Chrome, driven through the DevTools protocol by
# spec/support/browser/paginate-more.mjs. Needs Chrome (found on the
# PATH, in /Applications, or at CHROME=/path/to/chrome or CHROME_PATH, as
# the CI workflow sets it) and Node 22+: skipped without them, except in
# CI (CI=true), where they are set up and their absence is a failure.
#
# SCREENSHOTS=/some/dir keeps screenshots before and after loading, light
# and dark.
RSpec.describe 'the "Load more" script in a browser', :browser do
  include SiteHelpers

  def self.chrome
    chromes = ['/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', 'google-chrome', 'chromium',
               'chromium-browser']
    [ENV.fetch('CHROME', nil), ENV.fetch('CHROME_PATH', nil), *chromes].compact.reject(&:empty?).find do |path|
      path.include?('/') ? File.executable?(path) : system('which', path, out: File::NULL, err: File::NULL)
    end
  end

  def self.node?
    version, status = Open3.capture2('node', '--version')
    status.success? && version[/\d+/].to_i >= 22
  rescue SystemCallError
    false
  end

  def layout
    <<~HTML
      <!DOCTYPE html>
      <html lang="en"><head><meta charset="utf-8"><title>{{ page.title }}</title></head>
      <body style="font-family:sans-serif;margin:1rem"><main><h1>{{ page.title }}</h1>
      <ol data-paginate-items>{% for post in paginator.posts %}<li><a href="{{ post.url }}">{{ post.title }}</a></li>{% endfor %}</ol>
      {% pagination style: page.pstyle, loads: page.loads %}</main><footer>Footer</footer></body></html>
    HTML
  end

  def cross
    <<~HTML
      ---
      layout: null
      ---
      <!DOCTYPE html><html><head><title>Cross</title></head><body><ol data-paginate-items><li>One</li></ol>
      <nav class="pagination" data-spaceship="pagination" data-paginate-style="more" data-paginate-more="Load more">
      <ul class="pagination-list"><li><a href="https://example.com/page/2/" rel="next">Next</a></li></ul></nav></body></html>
    HTML
  end

  def site
    posts = (1..5).to_h { |n| [format('_posts/2024-01-%02d-post-%d.md', n, n), "---\ntitle: Post #{n}\n---\nText.\n"] }
    pages = { 'index.md' => 'Posts', 'infinite/index.md' => "Infinite\nloads: 1", 'broken/index.md' => 'Broken' }
    files = pages.to_h do |path, front|
      style = path.start_with?('infinite') ? 'infinite' : 'more'
      [path, "---\nlayout: list\ntitle: #{front}\npstyle: #{style}\npaginate:\n  per_page: 2\n---\n"]
    end
    build_site(posts.merge(files).merge('_layouts/list.html' => layout, 'cross.html' => cross),
               config: { 'permalink' => 'pretty',
                         'jekyll-spaceship' => { 'paginate-processor' => { 'css' => { 'dark' => 'auto' } } } })
  end

  before(:all) do
    unless self.class.chrome && self.class.node?
      missing = 'Chrome (CHROME=... or CHROME_PATH=...) and Node 22+'
      raise "the browser specs need #{missing}, which the CI workflow sets up" if ENV['CI']

      skip "needs #{missing}"
    end

    @built = site
    script = File.expand_path('../support/browser/paginate-more.mjs', __dir__)
    out, err, status = Open3.capture3('node', script, File.join(@built.dir, '_site'), self.class.chrome,
                                      *ENV.fetch('SCREENSHOTS', nil))
    raise "#{err}\n#{out}" unless status.success?

    @results = JSON.parse(out)
    raise @results['error'] if @results['error']
  end

  after(:all) { @built&.cleanup }

  # WCAG contrast of two `rgb()` colours
  def contrast(one, two)
    l = [one, two].map do |color|
      r, g, b = color.scan(/[\d.]+/).first(3).map { |c| c.to_f / 255 }
      [r, g, b].map { |c| c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055)**2.4 }
               .zip([0.2126, 0.7152, 0.0722]).sum { |c, w| c * w }
    end.sort.reverse
    (l[0] + 0.05) / (l[1] + 0.05)
  end

  # the first background that isn't transparent, else white
  def background(state)
    state['backgrounds'].compact.find { |color| color !~ /rgba\(.*, 0\)/ } || 'rgb(255, 255, 255)'
  end

  it 'turns the page links into a real, large button with a live region' do
    before = @results['before']
    expect(before['items']).to eq(['Post 5', 'Post 4'])
    expect(before['links']['hidden']).to be(true)
    expect(before['button']).to include('tag' => 'BUTTON', 'type' => 'button', 'text' => 'Load more')
    expect(before['button']['height']).to be >= 44
    expect(before['status']).to include('role' => 'status', 'text' => '')
  end

  it 'appends the next page, says so, moves focus to the first new item and updates the URL in place' do
    after = @results['after']
    expect(after['items']).to eq(['Post 5', 'Post 4', 'Post 3', 'Post 2'])
    expect(after['busy']).to be_nil
    expect(after['status']['text']).to eq('Loaded 2 more, 4 of 5')
    expect(after['focus']).to include('tag' => 'LI', 'text' => 'Post 3', 'tabindex' => '-1')
    expect(after['path']).to eq('/page/2/')
    expect(after['history']).to eq(@results['before']['history'])
    expect(after['links']['next']).to end_with('/page/3/')
  end

  it 'removes the button after the last page' do
    last = @results['last']
    expect(last['items'].size).to eq(5)
    expect(last['button']).to be_nil
    expect(last['status']['text']).to eq('Loaded 1 more, 5 of 5')
    expect(last['focus']['text']).to eq('Post 1')
    expect(last['path']).to eq('/page/3/')
  end

  it 'has text contrast of at least 4.5:1, light and dark' do
    %w[before after dark darkAfter].each do |name|
      state = @results[name]
      expect(contrast(state['button']['color'], state['button']['background'])).to be >= 4.5
      expect(contrast(state['status']['color'], background(state))).to be >= 4.5
    end
    expect(background(@results['dark'])).to eq('rgb(13, 17, 23)')
  end

  it 'loads by itself with style: infinite, `loads` times, keeping focus and the button' do
    infinite = @results['infinite']
    expect(infinite['items'].size).to eq(4)
    expect(infinite['path']).to eq('/infinite/page/2/')
    expect(infinite['button']['text']).to eq('Load more')
    expect(infinite['focus']['tag']).to eq('BODY')
  end

  it 'follows the link when the page fails to load' do
    expect(@results['broken']['path']).to eq('/broken/page/2/')
    expect(@results['broken']['items']).to eq(['Post 3', 'Post 2'])
  end

  it 'never fetches from another site' do
    expect(@results['cross']['button']).to be_nil
    expect(@results['cross']['links']['hidden']).to be(false)
  end

  it 'leaves the page links as they are without JavaScript' do
    skip 'Runtime.evaluate is disabled with scripts' if @results['noscript'].nil?
    expect(@results['noscript']['button']).to be_nil
    expect(@results['noscript']['links']['hidden']).to be(false)
  end
end
