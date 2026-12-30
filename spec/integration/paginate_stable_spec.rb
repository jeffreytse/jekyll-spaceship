# frozen_string_literal: true

# Stable page numbers: with `stable: true`, numbered pages are filled from
# the oldest item, so a numbered page keeps its items as newer ones arrive.
RSpec.describe 'stable pagination' do
  include SiteHelpers

  STABLE_LIST_LAYOUT = <<~HTML
    <title>{{ page.title }}</title>
    <ol>{% for item in paginator.items %}<li>{{ item.title }}</li>{% endfor %}</ol>
    <p id="pager">{{ paginator.page }}/{{ paginator.total_pages }}|{{ paginator.previous.url }}|{{ paginator.next.url }}</p>
    {% pagination window: 9 %}
  HTML

  # Post n is published on day n: P1 is the oldest
  def post(num, front = {})
    yaml = front.map { |k, v| "#{k}: #{v.is_a?(String) ? v : v.inspect}\n" }.join
    [format('_posts/2024-01-%02d-p%d.md', num, num), "---\ntitle: P#{num}\n#{yaml}---\nText.\n"]
  end

  def posts(range, front = {})
    range.to_h { |num| post(num, front) }
  end

  def page(paginate, front = '')
    "---\nlayout: list\n#{front}paginate:\n#{paginate.gsub(/^/, '  ')}---\n"
  end

  def build(files, config = {})
    @built = build_site({ '_layouts/list.html' => STABLE_LIST_LAYOUT }.merge(files),
                        config: { 'title' => 'Site', 'permalink' => 'pretty' }.merge(config))
  end

  # Adds posts to the built site and builds it again
  def add(range, front = {})
    posts(range, front).each { |path, text| File.write(File.join(@built.dir, path), text) }
    @built.site.process
  end

  def page_at(url)
    @built.site.pages.find { |p| p.url == url }
  end

  def items_at(url)
    page_at(url).pager.posts.map { |item| item.data['title'] }
  end

  # { url => titles } of the pages paginated from `source`
  def contents(source = '/blog/')
    @built.site.pages.select { |p| p.pager && p.data['paginated'] && p.data['paginated']['source'] == source }
          .to_h { |p| [p.url, p.pager.posts.map { |item| item.data['title'] }] }
  end

  def titles(range)
    range.map { |num| "P#{num}" }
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

  # Every numbered page of `before` is still there with the same items
  def expect_kept(before, after, source = '/blog/')
    before.each do |url, items|
      next if url == source

      expect(after[url]).to eq(items), "#{url} changed: #{items.inspect} -> #{after[url].inspect}"
    end
  end

  after { @built&.cleanup }

  describe 'pages' do
    it 'fills numbered pages from the oldest item, numbered from it; the page itself holds the rest' do
      build(posts(1..7).merge('blog/index.md' => page("per_page: 3\nstable: true\n")))
      expect(contents).to eq('/blog/' => %w[P7], '/blog/page/2/' => %w[P6 P5 P4], '/blog/page/1/' => %w[P3 P2 P1])
      expect(@built.html('blog/index.html').at('#pager').text).to eq('1/3||/blog/page/2/')
      expect(@built.html('blog/page/2/index.html').at('#pager').text).to eq('2/3|/blog/|/blog/page/1/')
      expect(@built.html('blog/page/1/index.html').at('#pager').text).to eq('3/3|/blog/page/2/|')
      expect(page_at('/blog/page/1/').data['title']).to eq('Site - page 1')
      expect(page_at('/blog/page/1/').data['paginated']).to include('page' => 3, 'total_pages' => 3)
    end

    it 'gives a full newest page no number until a newer item arrives' do
      build(posts(1..6).merge('blog/index.md' => page("per_page: 3\nstable: true\n")))
      expect(contents).to eq('/blog/' => %w[P6 P5 P4], '/blog/page/1/' => %w[P3 P2 P1])
      build(posts(1..2).merge('blog/index.md' => page("per_page: 3\nstable: true\n")))
      expect(contents).to eq('/blog/' => %w[P2 P1])
    end

    it 'leaves pages as they are without stable:' do
      build(posts(1..7).merge('blog/index.md' => page("per_page: 3\n")))
      expect(contents).to eq('/blog/' => %w[P7 P6 P5], '/blog/page/2/' => %w[P4 P3 P2], '/blog/page/3/' => %w[P1])
    end

    it 'links the pages in order with {% pagination %}' do
      build(posts(1..7).merge('blog/index.md' => page("per_page: 3\nstable: true\n")), 'baseurl' => '/sub')
      nav = @built.html('blog/index.html').at('nav.pagination')
      links = nav.css('li').map { |li| [li.text.strip, li.at('a')&.[]('href')] }
      expect(links).to eq([['Previous', nil], ['1', '/sub/blog/'], ['2', '/sub/blog/page/2/'], ['3', '/sub/blog/page/1/'],
                           ['Next', '/sub/blog/page/2/']])
      nav = @built.html('blog/page/1/index.html').at('nav.pagination')
      expect(nav.at('[aria-current]').text).to eq('3')
      expect(nav.at('.pagination-previous a')['href']).to eq('/sub/blog/page/2/')
    end
  end

  describe 'the guarantee' do
    it 'keeps the items of every numbered page as newer items arrive, one or many at a time' do
      build(posts(1..7).merge('blog/index.md' => page("per_page: 3\nstable: true\n")))
      seen = contents
      [8, 9, 10, 11..15, 16..25].each do |added|
        add(Array(added).flatten)
        now = contents
        expect_kept(seen, now)
        total = Array(added).flatten.last
        # the page itself holds what doesn't fill a page of 3 (or a full one)
        expect(now['/blog/'].size).to eq(total % 3 == 0 ? 3 : total % 3)
        expect(now.values.flatten).to match_array(titles(1..total))
        seen = now
      end
      expect(contents.keys.sort).to eq(%w[/blog/ /blog/page/1/ /blog/page/2/ /blog/page/3/ /blog/page/4/ /blog/page/5/
                                          /blog/page/6/ /blog/page/7/ /blog/page/8/])
    end

    it "changes the pages from an older item's place up to the newest when it is added" do
      build(posts([1, 2, 3, 5, 6, 7, 8]).merge('blog/index.md' => page("per_page: 2\nstable: true\n")))
      before = contents
      add([4])
      after = contents
      expect(after['/blog/page/1/']).to eq(before['/blog/page/1/'])
      expect(after['/blog/page/2/']).to eq(%w[P4 P3])
      expect(after['/blog/page/2/']).not_to eq(before['/blog/page/2/'])
    end
  end

  describe 'per_page: [first, then]' do
    it 'shows at least the first size on the page itself, numbered pages of the last size' do
      build(posts(1..7).merge('blog/index.md' => page("per_page: [2, 3]\nstable: true\n")))
      # 1 item left over is fewer than 2: the newest page of 3 joins it
      expect(contents).to eq('/blog/' => %w[P7 P6 P5 P4], '/blog/page/1/' => %w[P3 P2 P1])
      expect(page_at('/blog/page/1/').pager['per_page']).to eq(3)
      # page 1 holds 4 items: its per_page and the items shown say so
      expect(page_at('/blog/').pager.to_liquid['per_page']).to eq(4)
      expect([page_at('/blog/').pager.items_through, page_at('/blog/page/1/').pager.items_through]).to eq([4, 7])
      seen = contents
      (8..14).each do |num|
        add([num])
        expect_kept(seen, contents)
        expect(contents['/blog/'].size).to be_between(2, 4)
        seen = contents
      end
      expect(contents).to eq('/blog/' => %w[P14 P13], '/blog/page/4/' => %w[P12 P11 P10], '/blog/page/3/' => %w[P9 P8 P7],
                             '/blog/page/2/' => %w[P6 P5 P4], '/blog/page/1/' => %w[P3 P2 P1])
    end
  end

  describe 'counts' do
    it "gives each page's real size as its per_page, and counts the items shown through it" do
      build(posts(1..7).merge('blog/index.md' => page("per_page: 3\nstable: true\n")))
      pagers = %w[/blog/ /blog/page/2/ /blog/page/1/].map { |url| page_at(url).pager }
      expect(pagers.map { |pager| pager.to_liquid['per_page'] }).to eq([1, 3, 3])
      expect(pagers.map(&:items_through)).to eq([1, 4, 7])
    end

    it 'counts them with per_page: [5, 10]' do
      build(posts(1..23).merge('blog/index.md' => page("per_page: [5, 10]\nstable: true\n")))
      expect(contents.transform_values(&:size)).to eq('/blog/' => 13, '/blog/page/1/' => 10)
      pagers = %w[/blog/ /blog/page/1/].map { |url| page_at(url).pager }
      expect(pagers.map { |pager| pager.to_liquid['per_page'] }).to eq([13, 10])
      expect(pagers.map(&:items_through)).to eq([13, 23])
    end
  end

  describe 'offset and limit' do
    it 'skips the newest items with offset, and makes the newest pages only with limit' do
      build(posts(1..10).merge('blog/index.md' => page("per_page: 3\nstable: true\noffset: 1\nlimit: 2\n")))
      expect(contents).to eq('/blog/' => %w[P9 P8 P7], '/blog/page/2/' => %w[P6 P5 P4])
      seen = contents
      add([11])
      expect(contents).to eq('/blog/' => %w[P10], '/blog/page/3/' => %w[P9 P8 P7])
      expect_kept(seen.reject { |url, _| url == '/blog/page/2/' }, contents)
    end
  end

  describe 'groups' do
    it 'keeps group pages stable too, and can be set per group' do
      files = posts(1..5, 'tags' => ['ruby'])
      build(files.merge('blog/index.md' => page("per_page: 2\nstable: true\ngroup: tags\n")))
      expect(contents('/blog/tags/ruby/')).to eq('/blog/tags/ruby/' => %w[P5], '/blog/tags/ruby/page/2/' => %w[P4 P3],
                                                 '/blog/tags/ruby/page/1/' => %w[P2 P1])
      build(files.merge('blog/index.md' => page("per_page: 2\ngroup: { on: tags, stable: true }\n")))
      expect(contents('/blog/').keys).to eq(%w[/blog/ /blog/page/2/ /blog/page/3/])
      expect(contents('/blog/tags/ruby/')['/blog/tags/ruby/page/1/']).to eq(%w[P2 P1])
      build(files.merge('blog/index.md' => page("per_page: 2\nstable: true\ngroup: { on: tags, stable: false }\n")))
      expect(contents('/blog/').keys).to eq(%w[/blog/ /blog/page/2/ /blog/page/1/])
      expect(contents('/blog/tags/ruby/')['/blog/tags/ruby/page/3/']).to eq(%w[P1])
    end

    it 'leaves overview pages, which list groups, as they are' do
      files = (1..5).to_h { |num| post(num, 'tags' => ["t#{num}"]) }
      build(files.merge('blog/index.md' => page("per_page: 2\nstable: true\ngroup: tags\noverview: true\n")))
      expect(page_at('/blog/page/3/').pager.posts.map { |g| g['name'] }).to eq(%w[t5])
    end
  end

  describe 'links and lists' do
    it 'links the pages in page order, and keeps list order for lists' do
      build(posts(1..5).merge('blog/index.md' => page("per_page: 2\nstable: true\nlists: true\n")))
      paginator = page_at('/blog/page/2/').pager.to_liquid
      expect(paginator['items'].map { |i| i.data['title'] }).to eq(%w[P4 P3])
      expect(paginator.values_at('page', 'total_pages', 'url')).to eq([2, 3, '/blog/page/2/'])
      expect([paginator['previous']['url'], paginator['next']['url']]).to eq(['/blog/', '/blog/page/1/'])
      p4 = @built.site.posts.docs.find { |d| d.data['title'] == 'P4' }.data['lists']['blog']
      expect(p4.values_at('index', 'total')).to eq([2, 5])
      expect(p4['previous']['title']).to eq('P5')
    end
  end

  describe 'config' do
    it 'can be a site default, and warns of a bad value' do
      config = { 'jekyll-spaceship' => { 'paginate-processor' => { 'defaults' => { 'stable' => true } } } }
      build(posts(1..3).merge('blog/index.md' => page("per_page: 2\n")), config)
      expect(contents.keys).to eq(%w[/blog/ /blog/page/1/])
      warnings = capture_warnings { build(posts(1..3).merge('blog/index.md' => page("per_page: 2\nstable: yes please\n"))) }
      expect(warnings.grep(/stable must be true or false/).size).to eq(1)
      expect(contents.keys).to eq(%w[/blog/ /blog/page/2/])
    end

    it 'warns that :max in permalink moves pages' do
      warnings = capture_warnings { build(posts(1..3).merge('blog/index.md' => page("per_page: 2\nstable: true\npermalink: \"p/:num-of-:max/\"\n"))) }
      expect(warnings.grep(/:max/).size).to eq(1)
    end
  end
end
