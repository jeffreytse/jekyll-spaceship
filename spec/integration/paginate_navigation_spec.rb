# frozen_string_literal: true

# The {% pagination %} tag (issue #191): an accessible page navigation in
# either config, with options, translatable labels and default styles.
RSpec.describe 'the {% pagination %} tag' do
  include SiteHelpers

  def layout(tag = '{% pagination %}')
    <<~HTML
      <!DOCTYPE html>
      <html><head><title>{{ page.title }}</title><link rel="stylesheet" href="/style.css"></head>
      <body>#{tag}{{ content }}</body></html>
    HTML
  end

  def posts(count)
    (1..count).to_h { |n| [format('_posts/2024-01-%02d-post-%d.md', n, n), "---\ntitle: Post #{n}\n---\nText.\n"] }
  end

  def build(files, config = {})
    @built = build_site({ '_layouts/list.html' => layout }.merge(files), config: config)
  end

  def nav(path)
    @built.html(path).at('nav.pagination')
  end

  def items(nav)
    nav.css('li').map { |li| [li.text.strip, li.at('a')&.[]('href')] }
  end

  NAV_INDEX = "---\nlayout: list\npaginate:\n  per_page: 1\n---\n"

  after { @built&.cleanup }

  it 'renders Previous, the pages with gaps, and Next, linking with the baseurl' do
    build(posts(12).merge('index.md' => NAV_INDEX), 'baseurl' => '/sub', 'permalink' => 'pretty')
    nav = nav('page/6/index.html')
    expect(nav['aria-label']).to eq('Pagination')
    expect(nav.key?('data-paginate-nav')).to be(true)
    expect(nav['data-spaceship']).to be_nil
    expect(items(nav)).to eq([
      ['Previous', '/sub/page/5/'], ['1', '/sub/'], ['…', nil], ['4', '/sub/page/4/'], ['5', '/sub/page/5/'],
      ['6', '/sub/page/6/'], ['7', '/sub/page/7/'], ['8', '/sub/page/8/'], ['…', nil], ['12', '/sub/page/12/'],
      ['Next', '/sub/page/7/']
    ])
    expect(nav.css('[aria-current="page"]').map(&:text)).to eq(['6'])
    expect(nav.css('.pagination-gap span').map { |gap| gap['aria-hidden'] }).to eq(%w[true true])
  end

  it 'shows Previous and Next as disabled where they lead nowhere' do
    build(posts(3).merge('index.md' => NAV_INDEX), 'permalink' => 'pretty')
    expect(nav('index.html').at('.pagination-previous span').text).to eq('Previous')
    expect(nav('index.html').at('[aria-disabled]')).to be_nil
    expect(nav('page/3/index.html').at('.pagination-next a')).to be_nil
  end

  it 'takes options as arguments, Liquid values included' do
    tag = '{% pagination window: 0, ends: false, previous: "Newer", next: page.older, class: "pager", disabled: "hide" %}'
    @built = build_site(posts(5).merge('_layouts/list.html' => layout(tag), 'index.md' => NAV_INDEX.sub('---', "---\nolder: Older")),
                        config: { 'permalink' => 'pretty' })
    nav = @built.html('page/3/index.html').at('nav.pager')
    expect(items(nav).map(&:first)).to eq(%w[Newer … 3 … Older])
    expect(@built.html('index.html').at('.pager-previous')).to be_nil
  end

  it 'takes site defaults from the processor config, and translated labels from site.data' do
    build(posts(5).merge('index.md' => NAV_INDEX, '_data/pagination.yml' => "next: Suivant\nfr:\n  previous: Précédent\n"),
          'lang' => 'fr', 'permalink' => 'pretty',
          'jekyll-spaceship' => { 'paginate-processor' => { 'navigation' => { 'window' => 0, 'ends' => false, 'label' => 'Pages' } } })
    nav = nav('page/3/index.html')
    expect(nav['aria-label']).to eq('Pages')
    expect(items(nav).map(&:first)).to eq(%w[Précédent … 3 … Suivant])
  end

  def style(config = {})
    build(posts(3).merge('index.md' => NAV_INDEX), { 'permalink' => 'pretty' }.merge(config))
    @built.html('index.html').at('style[data-spaceship="pagination"]').text
  end

  def css(value)
    { 'jekyll-spaceship' => { 'paginate-processor' => { 'css' => value } } }
  end

  it 'adds its styles once, before the site stylesheets' do
    @built = build_site(posts(3).merge('_layouts/list.html' => layout('{% pagination %}{% pagination %}'),
                                       'index.md' => NAV_INDEX, 'about.md' => "---\nlayout: list\n---\n"),
                        config: { 'permalink' => 'pretty' })
    head = @built.html('index.html').at('head')
    styles = head.css('style[data-spaceship="pagination"]')
    expect(styles.size).to eq(1)
    expect(styles.first.next_element.name).to eq('link')
    expect(styles.first.text).to include('.pagination-current')
    expect(@built.output('about/index.html')).not_to include('data-spaceship')
  end

  it 'is light only by default, marks the current page without colour, and has large targets' do
    text = style
    expect(text).not_to include('prefers-color-scheme')
    expect(text).not_to include('opacity')
    expect(text).to include('.pagination-current{font-weight:600')
    expect(text).to match(/@media \(forced-colors:active\)\{\.pagination-current\{[^}]*border:[^}]*\}/)
    expect(text).to include('min-height:2.75em', 'min-width:2.75em')
  end

  it 'has a dark variant with its own background with css: { dark: true }, or following the system with dark: auto' do
    dark = style(css('dark' => true))
    expect(dark).not_to include('prefers-color-scheme')
    expect(dark).to match(/\.pagination\{[^}]*background:#0d1117/)
    auto = style(css('dark' => 'auto'))
    expect(auto).to match(/@media \(prefers-color-scheme:dark\)\{\.pagination\{[^}]*background:#0d1117/)
  end

  it 'leaves its styles out with css: false' do
    build(posts(3).merge('index.md' => NAV_INDEX), 'jekyll-spaceship' => { 'paginate-processor' => { 'css' => false } })
    expect(@built.html('index.html').at('style')).to be_nil
    expect(nav('index.html')).not_to be_nil
  end

  it "works with jekyll-paginate's config" do
    build(posts(3).merge('index.html' => "---\nlayout: list\n---\n"), 'paginate' => 1, 'paginate_path' => '/p/:num/')
    expect(items(nav('p/2/index.html'))).to eq([['Previous', '/'], ['1', '/'], ['2', '/p/2/'], ['3', '/p/3/'], ['Next', '/p/3/']])
  end

  it "works with jekyll-paginate-v2's config" do
    build(posts(3).merge('blog/index.html' => "---\nlayout: list\npagination:\n  enabled: true\n  per_page: 1\n---\n"))
    expect(items(nav('blog/page2/index.html')).map(&:last))
      .to eq(['/blog/', '/blog/', '/blog/page2/', '/blog/page3/', '/blog/page3/'])
  end

  it 'renders nothing on a page that is not paginated' do
    build(posts(3).merge('about.md' => "---\nlayout: list\n---\n"))
    expect(@built.output('about.html')).not_to include('<nav')
  end
end
