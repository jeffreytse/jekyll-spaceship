# frozen_string_literal: true

require 'date'

# The parts of the pagination engine (issue #191): config, where, sort,
# page sizes, URLs, the paginator object and the navigation.
RSpec.describe 'pagination engine' do
  item_class = Struct.new(:data)
  define_method(:item) { |data| item_class.new(data) }

  describe Jekyll::Spaceship::Paginate::Where do
    def match?(conditions, data)
      where = described_class.new(conditions)
      expect(where.errors).to eq([])
      where.match?(item(data))
    end

    def errors(conditions)
      described_class.new(conditions).errors.join("\n")
    end

    it 'matches an exact value, ignoring case, or an item of a list field' do
      expect(match?({ 'series' => 'News' }, 'series' => 'news')).to be(true)
      expect(match?({ 'tags' => 'ruby' }, 'tags' => %w[go ruby])).to be(true)
      expect(match?({ 'series' => 'news' }, 'series' => 'tech')).to be(false)
    end

    it 'reads category as categories and tag as tags, the fields Jekyll fills from both' do
      expect(match?({ 'category' => 'news', 'Tag' => 'ruby' }, 'categories' => %w[news x], 'tags' => %w[ruby])).to be(true)
      expect(match?({ 'category' => 'news' }, 'category' => 'news')).to be(false)
      expect(match?({ 'meta' => { 'category' => 'a' } }, 'meta' => { 'category' => 'a' })).to be(true)
    end

    it 'matches numbers and booleans by value, never a string by its text' do
      expect(match?({ 'weight' => 3 }, 'weight' => 3)).to be(true)
      expect(match?({ 'weight' => 3 }, 'weight' => '3')).to be(false)
      expect(match?({ 'pinned' => true }, 'pinned' => true)).to be(true)
      expect(match?({ 'pinned' => true }, 'pinned' => 'true')).to be(false)
    end

    it 'matches a list with any (the default), all or none of its values' do
      data = { 'tags' => %w[ruby go] }
      expect(match?({ 'tags' => %w[rust go] }, data)).to be(true)
      expect(match?({ 'tags' => { 'any' => %w[rust c] } }, data)).to be(false)
      expect(match?({ 'tags' => { 'all' => %w[ruby go] } }, data)).to be(true)
      expect(match?({ 'tags' => { 'all' => %w[ruby rust] } }, data)).to be(false)
      expect(match?({ 'tags' => { 'none' => %w[rust] } }, data)).to be(true)
      expect(match?({ 'tags' => { 'none' => %w[go] } }, data)).to be(false)
    end

    it 'matches a regular expression written /.../ or with regex:' do
      expect(match?({ 'title' => '/^post \d+$/i' }, 'title' => 'Post 12')).to be(true)
      expect(match?({ 'title' => { 'regex' => '^post' } }, 'title' => 'Post 12')).to be(false)
      expect(match?({ 'title' => { 'regex' => '^Post' } }, 'title' => 'Post 12')).to be(true)
      expect(match?({ 'tags' => '/^ru/' }, 'tags' => %w[go ruby])).to be(true)
    end

    it 'tells fields that exist from missing ones, empty values counting as missing' do
      expect(match?({ 'image' => { 'exists' => true } }, 'image' => 'a.png')).to be(true)
      expect(match?({ 'image' => { 'exists' => true } }, 'image' => '')).to be(false)
      expect(match?({ 'image' => { 'missing' => true } }, {})).to be(true)
      expect(match?({ 'image' => { 'exists' => false } }, 'image' => [])).to be(true)
      expect(match?({ 'author' => { 'exists' => true } }, 'author' => { 'name' => 'Ann' })).to be(true)
    end

    it 'compares numbers with min and max' do
      expect(match?({ 'weight' => { 'min' => 2, 'max' => 5 } }, 'weight' => 5)).to be(true)
      expect(match?({ 'weight' => { 'min' => 2 } }, 'weight' => 1)).to be(false)
      expect(match?({ 'weight' => { 'max' => 2 } }, 'weight' => '1')).to be(false)
    end

    it 'compares dates with min and max, reading only ISO 8601 strings as dates' do
      bounds = { 'date' => { 'min' => Date.new(2024, 1, 2), 'max' => '2024-01-31' } }
      expect(match?(bounds, 'date' => Time.new(2024, 1, 2, 10))).to be(true)
      expect(match?(bounds, 'date' => Time.new(2024, 2, 1))).to be(false)
      expect(match?(bounds, 'date' => '2024-01-15')).to be(true)
      expect(match?(bounds, 'date' => '2024-01-15T10:00:00+02:00')).to be(true)
      expect(match?(bounds, 'date' => 'January 15, 2024')).to be(false)
    end

    it 'never reads a string as a date outside date operations' do
      expect(match?({ 'code' => '2024-01-15' }, 'code' => '2024-01-15')).to be(true)
      expect(match?({ 'code' => 'jan 15' }, 'code' => '2024-01-15')).to be(false)
    end

    it 'matches a date field against a date value by day' do
      expect(match?({ 'date' => Date.new(2024, 1, 2) }, 'date' => Time.new(2024, 1, 2, 23))).to be(true)
    end

    it 'reads nested fields with dotted paths or nested maps, in any case' do
      data = { 'Author' => { 'name' => 'Ann', 'site' => { 'host' => 'x.org' } } }
      expect(match?({ 'author.name' => 'ann' }, data)).to be(true)
      expect(match?({ 'author' => { 'site' => { 'host' => 'x.org' } } }, data)).to be(true)
      expect(match?({ 'author.site.host' => 'y.org' }, data)).to be(false)
    end

    it 'combines groups with and / or' do
      conditions = { 'or' => [{ 'categories' => 'news' }, { 'and' => [{ 'tags' => 'ruby' }, { 'draft' => { 'missing' => true } }] }] }
      expect(match?(conditions, 'categories' => 'news')).to be(true)
      expect(match?(conditions, 'tags' => ['ruby'])).to be(true)
      expect(match?(conditions, 'tags' => ['ruby'], 'draft' => true)).to be(false)
    end

    it 'adds and leaves out items with or and none' do
      conditions = { 'or' => [{ 'category' => 'news' }, { 'pinned' => true }], 'tags' => { 'none' => ['old'] } }
      expect(match?(conditions, 'categories' => ['news'])).to be(true)
      expect(match?(conditions, 'pinned' => true)).to be(true)
      expect(match?(conditions, 'categories' => ['tech'])).to be(false)
      expect(match?(conditions, 'categories' => ['news'], 'tags' => ['old'])).to be(false)
    end

    it 'reserves only and / or: include and exclude are fields' do
      expect(match?({ 'include' => 'yes' }, 'include' => 'yes')).to be(true)
      expect(match?({ 'include' => 'yes' }, {})).to be(false)
      expect(match?({ 'exclude' => { 'missing' => true } }, 'pinned' => true)).to be(true)
      expect(match?({ 'exclude' => { 'missing' => true } }, 'exclude' => 'x')).to be(false)
    end

    it 'reads And, OR and the like as fields, as field names match in any case' do
      expect(match?({ 'Or' => 'x' }, 'or' => 'x')).to be(true)
      expect(match?({ 'OR' => %w[a b] }, 'or' => 'b')).to be(true)
      expect(match?({ 'And' => { 'missing' => true } }, 'and' => 1)).to be(false)
      expect(errors('Or' => 'x')).to eq('')
    end

    it 'names bad conditions and leaves them out instead of failing' do
      expect(errors('news')).to match(/where must be a map of fields/)
      expect(errors('title' => '/[/')).to match(/title: bad regular expression/)
      expect(errors('weight' => { 'more' => 1, 'min' => 1 })).to match(/weight: unknown operator `more`/)
      expect(errors('date' => { 'min' => 'last week' })).to match(/date: min must be a number or an ISO 8601 date, not "last week"/)
      expect(errors('or' => 'x')).to match(/or must be a list of conditions/)
      expect(described_class.new('title' => '/[/').match?(item('title' => 'a'))).to be(true)
    end
  end

  describe Jekyll::Spaceship::Paginate::Order do
    def titles(sort, items)
      order = described_class.new(sort)
      expect(order.errors).to eq([])
      order.sort(items.map { |data| item(data) }).map { |i| i.data['title'] }
    end

    let(:items) do
      [{ 'title' => 'Post 10', 'n' => 2, 'pinned' => true }, { 'title' => 'post 9', 'n' => nil },
       { 'title' => 'Élan', 'n' => 1 }, { 'title' => 'apple', 'n' => 2 }]
    end

    it 'sorts by one field, ascending, or descending with a leading -' do
      expect(titles('title', items)).to eq(['apple', 'Élan', 'post 9', 'Post 10'])
      expect(titles('-title', items)).to eq(['Post 10', 'post 9', 'Élan', 'apple'])
    end

    it 'sorts by several fields, keeping the given order of equal items' do
      expect(titles(%w[-n title], items)).to eq(['apple', 'Post 10', 'Élan', 'post 9'])
      expect(titles(['-pinned', 'n'], items)).to eq(['Post 10', 'Élan', 'apple', 'post 9'])
    end

    it 'puts empty values last in either direction, or first with empty: first' do
      expect(titles('n', items).last).to eq('post 9')
      expect(titles('-n', items).last).to eq('post 9')
      expect(titles({ 'by' => 'n', 'empty' => 'first' }, items).first).to eq('post 9')
    end

    it 'reverses every field with reverse: true' do
      expect(titles({ 'by' => 'title', 'reverse' => true }, items)).to eq(['Post 10', 'post 9', 'Élan', 'apple'])
    end

    it 'keeps the order the items come in with none' do
      expect(titles('none', items)).to eq(items.map { |i| i['title'] })
    end

    it 'names a bad sort and keeps the order' do
      order = described_class.new({ 'by' => 'n', 'empty' => 'middle', 'colour' => 1 })
      expect(order.errors.join("\n")).to match(/empty must be first or last/)
      expect(order.errors.join("\n")).to match(/unknown sort option `colour`/)
      expect(described_class.new(5).errors.join).to match(/sort must be a field, a list of fields or a map/)
    end
  end

  describe 'Paginate.split' do
    it 'cuts items into pages of per_page, the last size repeating' do
      expect(Jekyll::Spaceship::Paginate.split((1..12).to_a, [5, 10])).to eq([(1..5).to_a, (6..12).to_a])
      expect(Jekyll::Spaceship::Paginate.split((1..10).to_a, [2, 3])).to eq([[1, 2], [3, 4, 5], [6, 7, 8], [9, 10]])
      expect(Jekyll::Spaceship::Paginate.split((1..4).to_a, [3])).to eq([[1, 2, 3], [4]])
    end

    it 'makes at most limit pages, and one empty page for no items' do
      expect(Jekyll::Spaceship::Paginate.split((1..9).to_a, [2], 2)).to eq([[1, 2], [3, 4]])
      expect(Jekyll::Spaceship::Paginate.split([], [5, 10])).to eq([[]])
    end
  end

  describe Jekyll::Spaceship::Paginate::Urls::Nested do
    def links(url, pattern, permalink = 'date', total = nil)
      urls = described_class.new(url, pattern, permalink, total)
      [1, 2].map { |num| urls.link(num) }
    end

    it "keeps page 1 at the page's URL and nests later pages in the site's permalink style" do
      expect(links('/blog/', 'page/:num', 'pretty')).to eq(['/blog/', '/blog/page/2/'])
      expect(links('/blog/', 'page/:num', 'date')).to eq(['/blog/', '/blog/page/2.html'])
      expect(links('/blog/', 'page/:num', '/:categories/:title:output_ext')).to eq(['/blog/', '/blog/page/2.html'])
      expect(links('/blog/', 'page/:num', '/:categories/:title')).to eq(['/blog/', '/blog/page/2'])
      expect(links('/blog/', 'page/:num', '/:year/:title/')).to eq(['/blog/', '/blog/page/2/'])
    end

    it 'nests under a page with an extension, without one, or the site root' do
      expect(links('/blog.html', 'page/:num', 'date')).to eq(['/blog.html', '/blog/page/2.html'])
      expect(links('/blog', 'page/:num', '/:title')).to eq(['/blog', '/blog/page/2'])
      expect(links('/', 'page/:num', 'pretty')).to eq(['/', '/page/2/'])
      expect(links('/docs/index.html', 'page/:num', 'pretty')).to eq(['/docs/index.html', '/docs/page/2/'])
    end

    it 'keeps the ending a pattern gives, and takes absolute patterns, :num and :max' do
      expect(links('/blog/', 'p/:num/', 'date')).to eq(['/blog/', '/blog/p/2/'])
      expect(links('/blog/', 'p-:num.html', 'pretty')).to eq(['/blog/', '/blog/p-2.html'])
      expect(links('/blog/', '/archive/:num/', 'date')).to eq(['/blog/', '/archive/2/'])
      expect(links('/blog/', ':num-of-:max', 'pretty', 3)).to eq(['/blog/', '/blog/2-of-3/'])
    end

    it 'gives the pattern of later pages, absolute, for themes that build links from it' do
      expect(described_class.new('/blog/', 'page/:num', 'pretty').pattern).to eq('/blog/page/:num/')
    end
  end

  describe Jekyll::Spaceship::Paginate::Settings do
    def settings(front, site = {})
      described_class.new(front, site)
    end

    it 'reads a collection name, with the defaults' do
      s = settings('posts')
      expect(s.errors).to eq([])
      expect([s.collections, s.per_page, s.permalink, s.title, s.offset, s.limit])
        .to eq([['posts'], [10], 'page/:num', ':title - page :num', 0, 0])
    end

    it 'reads a map over the site defaults' do
      s = settings({ 'collections' => 'docs, notes', 'per_page' => [5, 10] }, { 'per_page' => 3, 'title' => ':title (:num)' })
      expect([s.collections, s.per_page, s.title]).to eq([%w[docs notes], [5, 10], ':title (:num)'])
    end

    it 'turns on with the defaults for true' do
      expect(settings(true).collections).to eq(['posts'])
    end

    it 'names every unknown key in one warning' do
      expect(settings({ 'collections' => 'posts', 'colour' => 1, 'sortt' => 2 }).errors)
        .to eq(['unknown paginate options `colour`, `sortt` are ignored'])
    end

    it 'names the new name of a renamed option' do
      s = settings({ 'items' => 'docs', 'colour' => 1 })
      expect(s.errors).to eq(['unknown paginate options `items`, `colour` are ignored; use collections: for items:'])
      expect(s.collections).to eq(['posts'])
    end

    it 'warns about bad values and uses the defaults' do
      s = settings({ 'per_page' => 'lots', 'collections' => 5, 'permalink' => 'page', 'title' => [], 'offset' => -1, 'limit' => 'x' })
      expect(s.errors.join("\n")).to include(
        'per_page must be a positive number or a list of them, not "lots"',
        'collections must be a collection name or a list of them, not 5',
        'permalink must have :num, not "page"',
        'title must be text, not []',
        'offset must be 0 or more, not -1',
        'limit must be 0 or more, not "x"'
      )
      expect([s.per_page, s.collections, s.permalink, s.offset, s.limit]).to eq([[10], ['posts'], 'page/:num', 0, 0])
    end

    it 'reads group levels and overview, off by default' do
      s = settings('posts')
      expect([s.levels, s.overview]).to eq([[], false])
      s = settings({ 'group' => ['category', { 'on' => 'date', 'by' => 'year' }], 'overview' => true })
      expect(s.errors).to eq([])
      expect(s.levels.map { |l| [l.field, l.by] }).to eq([['category', nil], %w[date year]])
      expect(s.overview).to be(true)
    end

    it 'names bad group and overview values, leaving them out' do
      s = settings({ 'group' => [{ 'by' => 'year' }, 'tags'], 'overview' => 'yes' })
      expect(s.errors).to eq(['group: group needs a field name in on:, not nil',
                              'overview must be true or false, not "yes"'])
      expect([s.levels.map(&:field), s.overview]).to eq([['tags'], false])
    end

    it 'has no JSON output: formats and fields are unknown' do
      expect(settings({ 'formats' => %w[html json], 'fields' => 'url' }).errors)
        .to eq(['unknown paginate options `formats`, `fields` are ignored'])
    end

    it "names only the page's own bad values; the site defaults are checked once (Settings.check)" do
      s = settings({ 'collections' => 'posts' }, { 'per_page' => 'lots', 'sort' => 7 })
      expect(s.errors).to eq([])
      expect([s.per_page, s.collections]).to eq([[10], ['posts']])
      expect(settings({ 'per_page' => 0 }, { 'per_page' => 'lots' }).errors)
        .to eq(['per_page must be a positive number or a list of them, not 0'])
      expect(described_class.check({ 'per_page' => 'lots', 'widht' => 1 })).to eq(
        ['unknown paginate options `widht` are ignored', 'per_page must be a positive number or a list of them, not "lots"']
      )
      expect(described_class.check(5)).to eq(['must be a map of options, not 5'])
    end

    it 'names where and sort errors and is invalid for a value of another type' do
      s = settings({ 'where' => { 'title' => '/[/' }, 'sort' => 7 })
      expect(s.errors.join("\n")).to match(/where: title: bad regular expression/).and match(/sort must be a field/)
      expect(settings(5).valid?).to be(false)
      expect(settings(5).errors).to eq(['paginate must be a collection name or a map of options, not 5'])
    end
  end

  describe Jekyll::Spaceship::Paginate::Paginator do
    links_class = Class.new do
      def link(num)
        num == 1 ? '/blog/' : "/blog/page/#{num}/"
      end
    end
    define_method(:links) { links_class }

    def paginator(num, total = 3)
      described_class.new(
        page: num, total_pages: total, items: %w[a b], per_page: [2, 5], total_items: 7,
        links: links.new
      ).to_liquid
    end

    it 'has clear names, with every link a number and a URL' do
      fields = paginator(2)
      expect(fields.slice('items', 'page', 'per_page', 'total_items', 'total_pages', 'url'))
        .to eq('items' => %w[a b], 'page' => 2, 'per_page' => 5, 'total_items' => 7, 'total_pages' => 3, 'url' => '/blog/page/2/')
      expect(fields.values_at('first', 'previous', 'next', 'last')).to eq(
        [{ 'num' => 1, 'url' => '/blog/' }, { 'num' => 1, 'url' => '/blog/' },
         { 'num' => 3, 'url' => '/blog/page/3/' }, { 'num' => 3, 'url' => '/blog/page/3/' }]
      )
      expect(fields['pages'].to_a).to eq([1, 2, 3].map { |n| { 'num' => n, 'url' => n == 1 ? '/blog/' : "/blog/page/#{n}/", 'current' => n == 2 } })
    end

    it 'has no previous on the first page and no next on the last' do
      expect(paginator(1).values_at('previous', 'previous_page', 'previous_page_path')).to eq([nil, nil, nil])
      expect(paginator(3).values_at('next', 'next_page', 'next_page_path')).to eq([nil, nil, nil])
      expect(paginator(1)['per_page']).to eq(2)
    end

    it "has the plugins' names too, for existing themes" do
      fields = paginator(2)
      expect(fields.slice('posts', 'total_posts', 'page_path', 'previous_page', 'previous_page_path', 'next_page',
                          'next_page_path', 'first_page', 'first_page_path', 'last_page', 'last_page_path')).to eq(
                            'posts' => %w[a b], 'total_posts' => 7, 'page_path' => '/blog/page/2/',
                            'previous_page' => 1, 'previous_page_path' => '/blog/', 'next_page' => 3,
                            'next_page_path' => '/blog/page/3/', 'first_page' => 1, 'first_page_path' => '/blog/',
                            'last_page' => 3, 'last_page_path' => '/blog/page/3/'
                          )
    end

    it 'has no page_trail, as jekyll-paginate-v2 without trail: (paginator.pages lists every page)' do
      expect(paginator(2)).to include('page_trail' => nil)
    end

    it 'makes only the entries of paginator.pages that are read' do
      counting = Class.new do
        attr_reader :calls

        def initialize
          @calls = 0
        end

        def link(num)
          @calls += 1
          "/p/#{num}/"
        end
      end.new
      pager = described_class.new(page: 500, total_pages: 1000, items: [], per_page: [1], total_items: 1000, links: counting)
      fields = pager.to_liquid
      expect(counting.calls).to be < 10
      output = Liquid::Template.parse(
        '{% for p in paginator.pages offset: 498 limit: 3 %}{{ p.num }}{{ p.current }} {% endfor %}{{ paginator.pages.size }}'
      ).render('paginator' => fields)
      expect(output).to eq('499false 500true 501false 1000')
      expect(counting.calls).to be < 20
      expect(fields['pages'].first).to eq('num' => 1, 'url' => '/p/1/', 'current' => false)
      expect(fields['pages'].last['num']).to eq(1000)
      expect(fields['pages'].first(2).map { |p| p['num'] }).to eq([1, 2])
      expect(fields['pages'].last(2).map { |p| p['num'] }).to eq([999, 1000])
      expect(fields['pages'][-1]['num']).to eq(1000)
    end

    describe 'in the style of a translated config' do
      def legacy(style, num, total = 3)
        described_class.new(page: num, total_pages: total, items: %w[a b], per_page: [2], total_items: 5,
                            links: links.new, style: style).to_liquid
      end

      it "gives jekyll-paginate's fields only, in its order" do
        fields = legacy(:v1, 2)
        expect(fields.keys).to eq(Jekyll::Spaceship::Paginate::Pager::V1_FIELDS)
        expect(fields.values).to eq([2, 2, %w[a b], 5, 3, 1, '/blog/', 3, '/blog/page/3/'])
      end

      it "gives jekyll-paginate-v2's fields only, in its order, with page_path from the link builder" do
        page_paths = Class.new(links) { define_method(:page_path) { |num| "#{link(num)}index.html" } }
        fields = described_class.new(page: 1, total_pages: 3, items: [], per_page: [2], total_items: 5,
                                     links: page_paths.new, style: :v2).to_liquid
        expect(fields.keys).to eq(Jekyll::Spaceship::Paginate::Pager::V2_FIELDS)
        expect(fields.values_at('page_path', 'previous_page_path', 'first_page_path', 'last_page_path', 'page_trail'))
          .to eq(['/blog/index.html', nil, '/blog/', '/blog/page/3/', nil])
      end

      it 'takes a page trail' do
        pager = described_class.new(page: 1, total_pages: 1, items: [], per_page: [2], total_items: 0,
                                    links: links.new, style: :v2)
        pager.page_trail = [{ 'num' => 1 }]
        expect(pager.to_liquid['page_trail']).to eq([{ 'num' => 1 }])
      end
    end

    it 'is a Pager, for the build cache' do
      pager = described_class.new(page: 1, total_pages: 1, items: [], per_page: [1], total_items: 0, links: links.new)
      expect(pager).to be_a(Jekyll::Spaceship::Paginate::Pager)
      expect([pager.page, pager.posts, pager.link(2)]).to eq([1, [], '/blog/page/2/'])
    end
  end

  describe Jekyll::Spaceship::Paginate::Navigation do
    def numbers(page, total, window = 2, ends = true)
      described_class.numbers(page, total, window, ends)
    end

    it 'lists the pages around the current one, the first and last, and gaps' do
      expect(numbers(1, 10)).to eq([1, 2, 3, :gap, 10])
      expect(numbers(5, 10, 1)).to eq([1, :gap, 4, 5, 6, :gap, 10])
      expect(numbers(10, 10, 1)).to eq([1, :gap, 9, 10])
    end

    it 'shows a page instead of a gap of one page' do
      expect(numbers(4, 10, 1)).to eq([1, 2, 3, 4, 5, :gap, 10])
      expect(numbers(1, 3, 0)).to eq([1, 2, 3])
    end

    it 'leaves out the first and last pages with ends: false' do
      expect(numbers(5, 10, 1, false)).to eq([:gap, 4, 5, 6, :gap])
    end

    def nav(page, total, options = {})
      html = described_class.render(page, total, ->(n) { n == 1 ? '/sub/' : "/sub/page/#{n}/" }, options)
      Nokogiri::HTML5.fragment(html)
    end

    it 'renders an accessible navigation with Previous, the pages, gaps and Next' do
      doc = nav(3, 9, 'window' => 1)
      root = doc.at('nav')
      expect([root['class'], root['aria-label']]).to eq(%w[pagination Pagination])
      expect(doc.css('li').map(&:text).map(&:strip)).to eq(%w[Previous 1 2 3 4 … 9 Next])
      expect(doc.at('a[aria-current="page"]')['href']).to eq('/sub/page/3/')
      expect(doc.at('a[rel="prev"]')['href']).to eq('/sub/page/2/')
      expect(doc.at('a[rel="next"]')['href']).to eq('/sub/page/4/')
      expect(doc.at('.pagination-gap')['aria-hidden']).to be_nil
    end

    it 'shows a disabled Previous on the first page, or none' do
      expect(nav(1, 3).at('.pagination-previous span.pagination-disabled').text).to eq('Previous')
      expect(nav(1, 3).at('[aria-disabled]')).to be_nil
      expect(nav(1, 3).at('.pagination-previous a')).to be_nil
      expect(nav(3, 3, 'disabled' => 'hide').at('.pagination-next')).to be_nil
    end

    it 'takes labels and a class prefix, and escapes them' do
      doc = nav(2, 3, 'previous' => 'Newer <', 'next' => 'Older', 'label' => 'Pages', 'class' => 'pager')
      expect(doc.at('nav')['class']).to eq('pager')
      expect(doc.at('nav')['aria-label']).to eq('Pages')
      expect(doc.at('.pager-previous a').inner_html).to eq('Newer &lt;')
      expect(doc.css('.pager-item').size).to eq(5)
    end

    it 'renders nothing for a single page' do
      expect(described_class.render(1, 1, ->(_) { '/' }, {})).to eq('')
    end
  end
end
