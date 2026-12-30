# frozen_string_literal: true

# Neighbours within a list: with `neighbours:`, each item of a paginated
# list (and of each of its groups) gets its place in that list in
# `page.lists`, and {% list_nav %} renders it.
RSpec.describe 'pagination neighbours' do
  include SiteHelpers

  NEIGHBOURS_POST_LAYOUT = <<~HTML
    <!DOCTYPE html>
    <html><head><title>{{ page.title }}</title><link rel="stylesheet" href="/style.css"></head>
    <body><p id="place">{% assign l = page.lists[page.show] %}{{ l.index }}/{{ l.total }}|{{ l.previous.title }}|{{ l.next.title }}</p>
    {{ content }}</body></html>
  HTML

  NEIGHBOURS_LIST_LAYOUT = "<ol>{% for item in paginator.items %}<li>{{ item.title }}</li>{% endfor %}</ol>{{ content }}"

  def post(date, title, front = {})
    yaml = { 'layout' => 'post' }.merge(front).map { |k, v| "#{k}: #{v.is_a?(String) ? v : v.inspect}\n" }.join
    ["_posts/#{date}-#{title.downcase.tr(' ', '-')}.md", "---\ntitle: #{title}\n#{yaml}---\nText of #{title}.\n"]
  end

  def page(paginate, front = '')
    "---\nlayout: list\n#{front}paginate:\n#{paginate.gsub(/^/, '  ')}---\n"
  end

  def build(files, config = {})
    @built = build_site({ '_layouts/post.html' => NEIGHBOURS_POST_LAYOUT, '_layouts/list.html' => NEIGHBOURS_LIST_LAYOUT }.merge(files),
                        config: { 'title' => 'Site', 'permalink' => 'pretty' }.merge(config))
  end

  def doc(title)
    @built.site.posts.docs.find { |d| d.data['title'] == title }
  end

  def lists(title)
    doc(title).data['lists']
  end

  def capture_warnings
    messages = []
    allow(Jekyll.logger).to receive(:warn).and_wrap_original do |original, topic, message = nil|
      messages << "#{topic} #{message}"
      original.call(topic, message)
    end
    yield
    messages
  end

  def series(show = 'guide')
    [post('2024-01-01', 'Part One', 'series' => 'guide', 'show' => show),
     post('2024-01-02', 'Part Two', 'series' => 'guide', 'show' => show),
     post('2024-01-03', 'Part Three', 'series' => 'guide', 'show' => show),
     post('2024-01-04', 'Other')].to_h
  end

  NEIGHBOURS_GUIDE = "where: { series: guide }\nsort: date\nper_page: 2\nneighbours: true\n"

  after { @built&.cleanup }

  describe 'a list' do
    it "gives each item its place, neighbours and the list's first page, named after the page" do
      build(series.merge('guide.md' => page(NEIGHBOURS_GUIDE, "title: The Guide\n")))
      one = { 'title' => 'Part One', 'url' => '/2024/01/01/part-one/' }
      two = { 'title' => 'Part Two', 'url' => '/2024/01/02/part-two/' }
      three = { 'title' => 'Part Three', 'url' => '/2024/01/03/part-three/' }
      expect(lists('Part Two')).to eq(
        'guide' => { 'name' => 'guide', 'title' => 'The Guide', 'url' => '/guide/', 'index' => 2, 'total' => 3,
                     'previous' => one, 'next' => three, 'first' => one, 'last' => three }
      )
      expect(lists('Part One')['guide'].values_at('index', 'previous', 'next')).to eq([1, nil, two])
      expect(lists('Part Three')['guide'].values_at('index', 'previous', 'next')).to eq([3, two, nil])
      expect(lists('Other')).to be_nil
      expect(@built.html('2024/01/02/part-two/index.html').at('#place').text).to eq('2/3|Part One|Part Three')
    end

    it 'is off by default' do
      build(series.merge('guide.md' => page(NEIGHBOURS_GUIDE.sub("neighbours: true\n", ''))))
      expect(lists('Part Two')).to be_nil
    end

    it 'takes its name from neighbours:, and an index page from its folder' do
      build(series('rails').merge('guides/index.md' => page(NEIGHBOURS_GUIDE.sub('true', 'rails'))))
      expect(lists('Part Two').keys).to eq(['rails'])
      expect(lists('Part Two')['rails']['url']).to eq('/guides/')
      build(series('guides').merge('guides/index.md' => page(NEIGHBOURS_GUIDE)))
      expect(lists('Part Two').keys).to eq(['guides'])
    end

    it 'follows the items the pages list: after offset, within limit' do
      build(series.merge('guide.md' => page("#{NEIGHBOURS_GUIDE}offset: 1\nlimit: 1\nper_page: 1\n")))
      expect(lists('Part One')).to be_nil
      expect(lists('Part Two')['guide'].values_at('index', 'total', 'next')).to eq([1, 1, nil])
      expect(lists('Part Three')).to be_nil
    end

    it 'can be a site default' do
      config = { 'jekyll-spaceship' => { 'paginate-processor' => { 'defaults' => { 'neighbours' => true } } } }
      build(series.merge('guide.md' => page(NEIGHBOURS_GUIDE.sub("neighbours: true\n", ''))), config)
      expect(lists('Part Two')['guide']['index']).to eq(2)
    end

    it 'warns of a bad value and makes no list' do
      warnings = capture_warnings { build(series.merge('guide.md' => page(NEIGHBOURS_GUIDE.sub('true', '[a, b]')))) }
      expect(warnings.grep(/neighbours must be true, false or a list name/).size).to eq(1)
      expect(lists('Part Two')).to be_nil
    end
  end

  describe 'grouped lists' do
    def tagged
      [post('2024-01-01', 'A', 'tags' => %w[Ruby Go], 'show' => 'ruby'),
       post('2024-01-02', 'B', 'tags' => %w[Ruby], 'show' => 'ruby'),
       post('2024-01-03', 'C', 'tags' => %w[Go], 'show' => 'go')].to_h
    end

    it "names each group's list after its slug, and the page's own list after the page" do
      build(tagged.merge('blog/index.md' => page("group: tags\nneighbours: true\n", "title: Blog\n")))
      expect(lists('A').keys).to contain_exactly('blog', 'ruby', 'go')
      expect(lists('A')['ruby']).to include('name' => 'ruby', 'title' => 'Ruby', 'url' => '/blog/tags/ruby/',
                                            'index' => 2, 'total' => 2, 'previous' => { 'title' => 'B', 'url' => '/2024/01/02/b/' })
      expect(lists('A')['go'].values_at('index', 'previous')).to eq([2, { 'title' => 'C', 'url' => '/2024/01/03/c/' }])
      expect(lists('A')['blog'].values_at('index', 'total', 'title')).to eq([3, 3, 'Blog'])
    end

    it 'prefixes the groups with a given name, and nests the slugs of nested groups' do
      files = [post('2024-01-01', 'A', 'category' => 'Books', 'sub' => 'Fiction'),
               post('2024-01-02', 'B', 'category' => 'Books', 'sub' => 'Fiction')].to_h
      build(files.merge('index.md' => page("group: [category, sub]\nneighbours: shelf\n")))
      expect(lists('A').keys).to contain_exactly('shelf', 'shelf/books', 'shelf/books/fiction')
      expect(lists('A')['shelf/books/fiction']['next']).to be_nil
    end

    it 'makes no list of an overview, whose items are groups' do
      build(tagged.merge('blog/index.md' => page("group: tags\noverview: true\nneighbours: true\n")))
      expect(lists('A').keys).to contain_exactly('ruby', 'go')
    end

    it 'keeps the first of two lists with the same name, with a warning' do
      files = tagged.merge('blog/index.md' => page("group: tags\nneighbours: true\n"),
                           'news/index.md' => page("group: tags\nneighbours: true\nsort: date\n"))
      warnings = capture_warnings { build(files) }
      expect(warnings.grep(/list name `ruby`/).size).to eq(1)
      expect(warnings.grep(/list name `ruby`/).first).to include('blog/index.md', 'news/index.md')
      expect(lists('A')['ruby']['url']).to eq('/blog/tags/ruby/')
    end
  end

  describe "an item's own `lists:` front matter" do
    it 'is kept, with a warning' do
      files = series.merge(post('2024-01-02', 'Part Two', 'series' => 'guide', 'lists' => 'mine').then { |k, v| { k => v } })
      warnings = capture_warnings { build(files.merge('guide.md' => page(NEIGHBOURS_GUIDE))) }
      expect(lists('Part Two')).to eq('mine')
      expect(warnings.grep(/Part Two|part-two/).grep(/lists/).size).to eq(1)
      expect(lists('Part Three')['guide']['previous']['title']).to eq('Part Two')
    end
  end

  describe 'rebuilds' do
    before { allow(Jekyll::Cache).to receive(:clear_if_config_changed) if defined?(Jekyll::Cache) }

    after(:all) { Jekyll::Spaceship::Manager.class_variable_set(:@@_processors, []) }

    it 'updates the neighbours around a new item, and their cached output' do
      build(series.merge('guide.md' => page(NEIGHBOURS_GUIDE)))
      processor = Jekyll::Spaceship::Manager.processors.find { |p| p.is_a?(Jekyll::Spaceship::PaginateProcessor) }
      before = processor.cache_dependency(doc('Part Three'), :post_render)
      unchanged = processor.cache_dependency(doc('Other'), :post_render)
      expect(before).not_to be_nil

      File.write(File.join(@built.dir, '_posts/2024-01-02-part-two-and-a-half.md'),
                 "---\ntitle: Part Two and a Half\nlayout: post\nseries: guide\nshow: guide\ndate: 2024-01-02 12:00\n---\nMore.\n")
      @built.site.process

      expect(processor.cache_dependency(doc('Part Three'), :post_render)).not_to eq(before)
      expect(processor.cache_dependency(doc('Other'), :post_render)).to eq(unchanged)
      expect(@built.html('2024/01/03/part-three/index.html').at('#place').text).to eq('4/4|Part Two and a Half|')
      expect(@built.html('2024/01/02/part-two/index.html').at('#place').text).to eq('2/4|Part One|Part Two and a Half')
    end

    it "keeps nothing from the last build: an item that leaves a list, or a list turned off, has no place" do
      build(series.merge('guide.md' => page(NEIGHBOURS_GUIDE)))
      File.write(File.join(@built.dir, '_posts/2024-01-01-part-one.md'), "---\ntitle: Part One\nlayout: post\n---\nGone.\n")
      @built.site.process
      expect(lists('Part One')).to be_nil
      expect(lists('Part Two')['guide'].values_at('index', 'previous')).to eq([1, nil])

      File.write(File.join(@built.dir, 'guide.md'), page(NEIGHBOURS_GUIDE.sub("neighbours: true\n", '')))
      @built.site.process
      expect(lists('Part Two')).to be_nil
      expect(@built.html('2024/01/02/part-two/index.html').at('#place').text).to eq('/||')
    end

    it 'clears the places it gave when the same items are listed again' do
      build(series.merge('guide.md' => page(NEIGHBOURS_GUIDE)))
      item = doc('Part Two')
      Jekyll::Spaceship::Paginate::Neighbours.reset
      expect(item.data).not_to have_key('lists')
    end
  end

  describe '{% list_nav %}' do
    NEIGHBOURS_NAV_LAYOUT = <<~HTML
      <!DOCTYPE html>
      <html><head><title>{{ page.title }}</title><link rel="stylesheet" href="/style.css"></head>
      <body>TAG{{ content }}</body></html>
    HTML

    def build_nav(tag, files = {}, config = {})
      build(series.merge('_layouts/post.html' => NEIGHBOURS_NAV_LAYOUT.sub('TAG', tag), 'guide.md' => page(NEIGHBOURS_GUIDE, "title: The Guide\n"))
                  .merge(files), config)
    end

    def nav(path)
      @built.html(path).at('nav.list-nav')
    end

    it 'renders the position and the previous and next items, with the baseurl' do
      build_nav('{% list_nav guide %}', {}, 'baseurl' => '/sub')
      nav = nav('2024/01/02/part-two/index.html')
      expect(nav['aria-label']).to eq('The Guide')
      expect(nav['data-spaceship']).to eq('list-nav')
      expect(nav.at('.list-nav-position').text).to eq('Part 2 of 3 in The Guide')
      expect(nav.at('.list-nav-position a')['href']).to eq('/sub/guide/')
      links = nav.css('.list-nav-list a').map { |a| [a['rel'], a['href'], a.at('.list-nav-label').text, a.at('.list-nav-title').text] }
      expect(links).to eq([['prev', '/sub/2024/01/01/part-one/', 'Previous', 'Part One'],
                           ['next', '/sub/2024/01/03/part-three/', 'Next', 'Part Three']])
      expect(nav('2024/01/01/part-one/index.html').css('.list-nav-previous')).to be_empty
    end

    it 'escapes titles' do
      build_nav('{% list_nav guide %}', { 'guide.md' => page(NEIGHBOURS_GUIDE, "title: \"<b>Guide</b>\"\n") })
      expect(nav('2024/01/02/part-two/index.html').at('.list-nav-position').inner_html).to include('&lt;b&gt;Guide&lt;/b&gt;')
    end

    it 'takes the only list of the item without a name, a Liquid value or a quoted name' do
      build_nav('{% list_nav %}|{% list_nav page.show %}|{% list_nav "guide" %}')
      expect(@built.html('2024/01/02/part-two/index.html').css('nav.list-nav').size).to eq(3)
    end

    it 'renders nothing for an item outside the list, or a list of several without a name' do
      build_nav('{% list_nav guide %}{% list_nav %}', { 'blog.md' => page("neighbours: true\nwhere: { series: guide }\n") })
      expect(nav('2024/01/04/other/index.html')).to be_nil
      expect(@built.html('2024/01/02/part-two/index.html').css('nav.list-nav').size).to eq(1)
    end

    it 'takes labels from arguments, then _data/pagination.yml per language' do
      data = "list_nav:\n  previous: Back\nfr:\n  list_nav:\n    next: Suivant\n    position: \"Partie :index sur :total\"\n"
      build_nav('{% list_nav guide, previous: "Avant", label: "Série :title" %}',
                { '_data/pagination.yml' => data }, 'lang' => 'fr')
      nav = nav('2024/01/02/part-two/index.html')
      expect(nav['aria-label']).to eq('Série The Guide')
      expect(nav.at('.list-nav-position').text).to eq('Partie 2 sur 3')
      expect(nav.css('.list-nav-label').map(&:text)).to eq(%w[Avant Suivant])
    end

    it 'adds light styles once, before the site styles, with dark as an option' do
      build_nav('{% list_nav guide %}{% list_nav guide %}')
      styles = @built.html('2024/01/02/part-two/index.html').css('head style[data-spaceship="pagination"]')
      expect(styles.size).to eq(1)
      expect(styles.first.next_element.name).to eq('link')
      expect(styles.first.text).to include('--list-nav-color:#0969da', '.list-nav-link{')
      expect(styles.first.text).not_to include('#0d1117')

      config = { 'jekyll-spaceship' => { 'paginate-processor' => { 'css' => { 'dark' => true } } } }
      build_nav('{% list_nav guide %}', {}, config)
      expect(@built.html('2024/01/02/part-two/index.html').at('head style').text).to include('background:#0d1117')
    end
  end
end
