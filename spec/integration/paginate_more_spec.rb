# frozen_string_literal: true

# {% pagination style: more %} and style: infinite: the page links,
# enhanced by a small script into a "Load more" button that appends the
# next page's items in place (the browser side is in
# spec/e2e/paginate_more_browser_spec.rb).
RSpec.describe 'the "Load more" style of {% pagination %}' do
  include SiteHelpers

  def layout(tag)
    <<~HTML
      <!DOCTYPE html>
      <html><head><title>{{ page.title }}</title></head>
      <body><ol data-paginate-items>{% for post in paginator.posts %}<li>{{ post.title }}</li>{% endfor %}</ol>
      #{tag}<footer>Footer</footer></body></html>
    HTML
  end

  def posts(count)
    (1..count).to_h { |n| [format('_posts/2024-01-%02d-post-%d.md', n, n), "---\ntitle: Post #{n}\n---\nText.\n"] }
  end

  def index(paginate = "\n  per_page: 2")
    "---\nlayout: list\npaginate:#{paginate}\n---\n"
  end

  def build(tag: '{% pagination style: more %}', files: {}, config: {}, paginate: "\n  per_page: 2")
    files = posts(5).merge('_layouts/list.html' => layout(tag), 'index.md' => index(paginate)).merge(files)
    @built = build_site(files, config: { 'permalink' => 'pretty' }.merge(config))
  end

  def nav(path = 'index.html')
    @built.html(path).at('nav[data-paginate-nav]')
  end

  def scripts(path = 'index.html')
    @built.html(path).css('script[data-spaceship="pagination"]')
  end

  def processor(options)
    { 'jekyll-spaceship' => { 'paginate-processor' => options } }
  end

  after { @built&.cleanup }

  it 'keeps the page links and describes the button, the status and the counts on the nav' do
    build
    nav = nav('page/2/index.html')
    expect(nav.css('a').map { |a| a['href'] }).to include('/', '/page/3/')
    expect(nav['data-paginate-style']).to eq('more')
    expect(nav['data-paginate-button']).to eq('Load more')
    expect(nav['data-paginate-loading']).to eq('Loading…')
    expect(nav['data-paginate-loaded']).to eq('Loaded :count more, :shown of :total')
    expect(nav['data-paginate-shown']).to eq('4')
    expect(nav['data-paginate-total']).to eq('5')
    expect(nav['data-paginate-loads']).to be_nil
    expect(nav('page/3/index.html')['data-paginate-shown']).to eq('5')
  end

  it 'adds its script once per page, at the end of the body, and not to pages that do not use it' do
    build(tag: '{% pagination style: more %}{% pagination style: more %}', files: { 'about.md' => "---\nlayout: list\n---\n" })
    expect(scripts.size).to eq(1)
    expect(scripts.first.parent.name).to eq('body')
    expect(scripts.first.next_element).to be_nil
    expect(@built.output('about/index.html')).not_to include('<script')
    @built.cleanup
    build(tag: '{% pagination %}')
    expect(nav['data-paginate-style']).to be_nil
    expect(scripts).to be_empty
  end

  it 'takes the label of the button from button:, and warns of more:' do
    warnings = logged { build(tag: '{% pagination style: more, button: "Show more", more: "Old" %}') }
    expect(nav['data-paginate-button']).to eq('Show more')
    expect(warnings).to match(/\{% pagination %\}: unknown option `more` is ignored/)
  end

  it 'adds its script, which never evaluates text or sets HTML, even with css: false' do
    build(config: processor('css' => false))
    expect(@built.html('index.html').at('style')).to be_nil
    script = scripts.first
    expect(script['src']).to be_nil
    expect(script.text).not_to match(/\beval\b|innerHTML|outerHTML|insertAdjacentHTML|document\.write|new Function/)
    expect(script.text).not_to include('</')
  end

  it 'loads when scrolled to with style: infinite, at most `loads` times' do
    build(tag: '{% pagination style: infinite %}')
    expect(nav['data-paginate-style']).to eq('infinite')
    expect(nav['data-paginate-loads']).to eq('3')
    @built.cleanup
    build(tag: '{% pagination style: "infinite", loads: 5 %}')
    expect(nav['data-paginate-loads']).to eq('5')
  end

  it 'takes the style and its labels from the site defaults and _data/pagination.yml' do
    labels = "button: Show more\nfr:\n  loading: Chargement…\n  loaded: ':count de plus, :shown sur :total'\n"
    build(tag: '{% pagination %}', files: { '_data/pagination.yml' => labels },
          config: processor('navigation' => { 'style' => 'infinite', 'loads' => 2 }).merge('lang' => 'fr'))
    expect(nav['data-paginate-style']).to eq('infinite')
    expect(nav['data-paginate-loads']).to eq('2')
    expect(nav['data-paginate-button']).to eq('Show more')
    expect(nav['data-paginate-loading']).to eq('Chargement…')
    expect(nav['data-paginate-loaded']).to eq(':count de plus, :shown sur :total')
    expect(scripts.size).to eq(1)
  end

  it 'names an unknown style and shows the page links alone' do
    warnings = logged { build(tag: '{% pagination style: "endless" %}') }
    expect(warnings).to include('style', 'endless')
    expect(nav['data-paginate-style']).to be_nil
    expect(scripts).to be_empty
  end

  it 'counts the items shown through each page with page sizes that vary' do
    build(paginate: "\n  per_page: [1, 3]")
    expect(%w[index.html page/2/index.html page/3/index.html].map { |path| nav(path)['data-paginate-shown'] })
      .to eq(%w[1 4 5])
  end

  it 'counts them on stable pages, whose page 1 holds the items left over' do
    build(files: posts(7), paginate: "\n  per_page: 3\n  stable: true")
    expect(%w[index.html page/2/index.html page/1/index.html].map { |path| nav(path)['data-paginate-shown'] })
      .to eq(%w[1 4 7])
    expect(nav['data-paginate-total']).to eq('7')
    # the script says "Loaded :count more, :shown of :total" with the next page's count
    expect(nav['data-paginate-loaded']).to eq('Loaded :count more, :shown of :total')
    expect(nav.at('a[rel~="next"]')['href']).to eq('/page/2/')
  end

  it "counts them with jekyll-paginate's config" do
    build(files: { 'index.md' => '', 'index.html' => "---\nlayout: list\n---\n" }, config: { 'paginate' => 2 })
    expect(nav('page2/index.html')['data-paginate-shown']).to eq('4')
    expect(nav('page3/index.html')['data-paginate-total']).to eq('5')
  end

  it 'styles the button: at least 44px, in the light and dark styles' do
    build(config: processor('css' => { 'dark' => 'auto' }))
    css = @built.html('index.html').at('style[data-spaceship="pagination"]').text
    expect(css).to match(/\.pagination-more-button\{[^}]*min-height:2\.75em/)
    expect(css).to match(/\.pagination-more-button\{[^}]*background:var\(--pagination-accent\)/)
    expect(css).to include('.pagination-status{')
  end

  it 'marks the items of the built-in list for the script' do
    config = processor('pages' => [{ 'permalink' => '/archive/', 'title' => 'Archive',
                                     'paginate' => { 'per_page' => 2 } }], 'navigation' => { 'style' => 'more' })
    @built = build_site(posts(5), config: { 'permalink' => 'pretty' }.merge(config))
    html = @built.html('archive/index.html')
    expect(html.css('[data-paginate-items] > li').size).to eq(2)
    expect(html.at('nav')['data-paginate-style']).to eq('more')
    expect(html.css('script[data-spaceship="pagination"]').size).to eq(1)
  end
end
