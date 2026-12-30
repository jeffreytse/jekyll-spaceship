# frozen_string_literal: true

# Pagination (paginate-processor), one context per problem of issue #188.
# Compatibility with the two plugins' output is in paginate_golden_spec.rb.
RSpec.describe 'pagination (paginate-processor)' do
  include SiteHelpers

  LIST = <<~HTML
    <title>{{ page.title }}</title>
    <ol>{% for post in paginator.posts %}<li>{{ post.title }}</li>{% endfor %}</ol>
    <p id="nav">{{ paginator.previous_page_path | relative_url }}|{{ paginator.next_page_path | relative_url }}</p>
    {{ content }}
  HTML

  def post(date, title, front = '')
    ["_posts/#{date}-#{title.downcase.tr(' ', '-')}.md", "---\ntitle: #{title}\n#{front}---\nText.\n"]
  end

  def posts(count)
    (1..count).to_h { |n| post(format('2024-01-%02d', n), "Post #{n}") }
  end

  def page(pagination, front = '', body = "Body.\n")
    "---\nlayout: list\n#{front}pagination:\n#{pagination.gsub(/^/, '  ')}---\n#{body}"
  end

  def build(files, config = {})
    @built = build_site({ '_layouts/list.html' => LIST }.merge(files), config: { 'title' => 'Site' }.merge(config))
  end

  # the paginated pages of a source page, first to last
  def pages_of(source)
    @built.site.pages.select do |p|
      p.pager && [p.path, (p.source_page.path if p.respond_to?(:source_page))].include?(source)
    end.sort_by { |p| p.pager.page }
  end

  def titles(page)
    page.pager.posts.map { |p| p.data['title'] }
  end

  after { @built&.cleanup }

  describe 'compatibility' do
    it 'is on by default and does nothing without pagination config' do
      warnings = logged { build(posts(3).merge('index.html' => "---\nlayout: list\n---\n")) }
      expect(@built.site.pages.map(&:url)).to eq(['/'])
      expect(@built.site.pages.first.pager).to be_nil
      expect(warnings).not_to match(/Paginate/)
    end

    it 'is in the default processors' do
      expect(Jekyll::Spaceship::Config::DEFAULT_CONFIG['processors']).to include('paginate-processor')
    end

    it 'does nothing when the processor is not in the processors list' do
      build(posts(3).merge('index.html' => page("enabled: true\nper_page: 1\n")),
            'jekyll-spaceship' => { 'processors' => ['table-processor'] })
      expect(@built.site.pages.size).to eq(1)
    end

    it 'leaves a page whose front matter turns the processor off alone' do
      build(posts(3).merge('index.html' => page("enabled: true\nper_page: 1\n", "jekyll-spaceship: false\n")))
      expect(@built.site.pages.size).to eq(1)
    end

    %w[Jekyll::Paginate::Pagination Jekyll::PaginateV2].each do |constant|
      it "steps aside with a warning saying how to migrate when #{constant} is loaded" do
        stub_const(constant, Class.new)
        Jekyll::Spaceship::Paginate::Legacy.instance_variable_set(:@warned, nil)
        warnings = logged { build(posts(3).merge('index.html' => page("enabled: true\nper_page: 1\n")), 'paginate' => 1) }
        expect(@built.site.pages.size).to eq(1)
        expect(warnings).to match(/remove jekyll-paginate.* from your Gemfile and from `plugins:`/)
      end
    end

    it 'warns that the other plugin is loaded once per build' do
      stub_const('Jekyll::PaginateV2', Class.new)
      warnings = logged do
        build(posts(3).merge('index.html' => page("enabled: true\nper_page: 1\n")))
        @built.site.process
      end
      expect(warnings.scan(/jekyll-paginate-v2 is loaded/).size).to eq(2)
    end

    it 'uses its own pagination: front matter over paginate: for the same page' do
      build(posts(3).merge('index.html' => page("enabled: true\nper_page: 2\n")), 'paginate' => 1)
      expect(pages_of('index.html').map { |p| p.pager.to_liquid['per_page'] }).to eq([2, 2])
    end
  end

  describe 'URLs' do
    it 'keeps the first page at the page URL with jekyll-paginate config' do
      build(posts(3).merge('index.html' => "---\nlayout: list\n---\n"), 'paginate' => 2)
      expect(@built.site.pages.map(&:url)).to eq(['/', '/page2/'])
      expect(@built.html('page2/index.html').at('#nav').text).to eq('/|')
    end

    {
      'pretty' => ['/blog/', '/blog/page2/', 'blog/page2/index.html'],
      'date' => ['/blog.html', '/blog/page2/', 'blog/page2/index.html'],
      '/:categories/:title' => ['/blog', '/blog/page2/', 'blog/page2/index.html']
    }.each do |style, (first, second, file)|
      it "follows #{style} permalinks with canonical_urls, without index.html, keeping the first URL" do
        build(posts(3).merge('blog.md' => page("enabled: true\nper_page: 2\ncanonical_urls: true\n")),
              'permalink' => style, 'baseurl' => '/sub')
        first_page, second_page = pages_of('blog.md')
        expect([first_page.url, second_page.url]).to eq([first, second])
        expect(second_page.pager.to_liquid.values_at('page_path', 'previous_page_path')).to eq([second, first])
        expect(@built.html(file).at('#nav').text).to eq("/sub#{first}|")
      end
    end

    it 'keeps jekyll-paginate-v2 URLs, with paths that leave index.html out and the baseurl to themes' do
      build(posts(5).merge('blog/index.html' => page("enabled: true\nper_page: 2\n")), 'baseurl' => '/sub')
      pages = pages_of('blog/index.html')
      expect(pages.map(&:url)).to eq(['/blog/index.html', '/blog/page2/index.html', '/blog/page3/index.html'])
      expect(pages.map { |p| p.pager.to_liquid['page_path'] }).to eq(['/blog/', '/blog/page2/', '/blog/page3/'])
      expect(@built.html('blog/page2/index.html').at('#nav').text).to eq('/sub/blog/|/sub/blog/page3/')
    end

    it 'builds every path with one function, so paginator and trail agree' do
      build(posts(7).merge('index.html' => page("enabled: true\nper_page: 1\ntrail:\n  before: 2\n  after: 2\n")))
      pages = pages_of('index.html')
      path = pages.to_h { |p| [p.pager.page, p.pager['page_path']] }
      pages.each do |p|
        fields = p.pager.to_liquid
        expect(fields['page_trail'].to_h { |t| [t['num'], t['path']] }).to eq(path.slice(*fields['page_trail'].map { |t| t['num'] }))
        expect(fields['next_page_path']).to eq(path[fields['next_page']])
        expect(fields['previous_page_path']).to eq(path[fields['previous_page']])
        expect([fields['first_page_path'], fields['last_page_path']]).to eq([path[1], path[7]])
      end
    end

    it 'takes a permalink pattern with :num and :max' do
      build(posts(3).merge('index.html' => page("enabled: true\nper_page: 1\npermalink: /p/:num-of-:max/\n")))
      expect(pages_of('index.html').map(&:url)).to eq(['/index.html', '/p/2-of-3/index.html', '/p/3-of-3/index.html'])
    end

    it 'raises an error when two pages would be written to the same file' do
      expect do
        build(posts(3).merge('index.html' => page("enabled: true\n"), 'other.html' => page("enabled: true\n")))
      end.to raise_error(Jekyll::Spaceship::PaginateError, %r{page 1 of .*\.html and page 1 of .*\.html would both be written to /index.html})
    end

    it 'raises an error when a later page would overwrite another file' do
      expect do
        build(posts(3).merge('index.html' => "---\nlayout: list\n---\n", 'page2.md' => "---\npermalink: /page2/\n---\n"),
              'paginate' => 1)
      end.to raise_error(Jekyll::Spaceship::PaginateError, %r{/page2/index.html})
    end
  end

  describe 'templates' do
    it 'paginates a Markdown page in any folder' do
      build(posts(3).merge('docs/list.md' => page("enabled: true\nper_page: 2\n", '', "Some **bold**.\n")))
      expect(pages_of('docs/list.md').map(&:url)).to eq(['/docs/index.html', '/docs/page2/index.html'])
      expect(@built.output('docs/page2/index.html')).to include('<strong>bold</strong>')
    end

    it 'copies front matter, front matter defaults, layout and Liquid to later pages' do
      layouts = { '_my_layouts/sub/list.html' => "{{ page.custom }}/{{ page.banner }}/{{ paginator.page }}|{{ content }}" }
      build(posts(3).merge(layouts).merge('index.md' => <<~MD),
        ---
        layout: sub/list
        custom: mine
        pagination:
          enabled: true
          per_page: 2
        ---
        Page {{ paginator.page }} of {{ paginator.total_pages }}
      MD
            'layouts_dir' => '_my_layouts',
            'defaults' => [{ 'scope' => { 'path' => '' }, 'values' => { 'banner' => 'hello' } }])
      expect(@built.output('page2/index.html')).to start_with('mine/hello/2|<p>Page 2 of 2</p>')
    end

    it 'adds the pages before the generators of other plugins run' do
      generator = Jekyll::Spaceship::Paginate::Generator
      expect(Jekyll::Plugin::PRIORITIES[generator.priority]).to be > Jekyll::Plugin::PRIORITIES[:normal]
      expect(generator.safe).to be(true)
    end
  end

  describe 'titles' do
    it 'titles later pages with the title pattern and leaves the first page title alone' do
      build(posts(3).merge('index.html' => page("enabled: true\nper_page: 1\ntitle: ':title (:num/:max)'\n", "title: Blog\n")))
      expect(pages_of('index.html').map { |p| p.data['title'] }).to eq(['Blog', 'Blog (2/3)', 'Blog (3/3)'])
    end

    it 'fills in every placeholder once, keeping a title that has one' do
      build(posts(2).merge('index.html' => page("enabled: true\nper_page: 1\ntitle: ':title (:num, :num)'\n", "title: 'Season :num'\n")))
      expect(pages_of('index.html').map { |p| p.data['title'] }).to eq(['Season :num', 'Season :num (2, 2)'])
    end

    it 'leaves an untitled first page untitled (jekyll-paginate-v2 #251)' do
      build(posts(2).merge('index.html' => page("enabled: true\nper_page: 1\n")))
      expect(pages_of('index.html').map { |p| p.data['title'] }).to eq([nil, 'Site - page 2'])
    end
  end

  describe 'filtering' do
    let(:tagged) do
      {}.merge(
        [post('2024-01-01', 'A', "tags: [ruby]\ncategories: [news]\nauthor: ann\n"),
         post('2023-01-02', 'B', "tags: [go]\nauthor: bob\n"),
         post('2024-01-03', 'C', "tags: [ruby, go]\ncategories: [news, tech]\n"),
         post('2024-01-04', 'D', "categories: [tech]\n")].to_h
      )
    end

    def list(options)
      build(tagged.merge('index.html' => page("enabled: true\n#{options}")))
      titles(pages_of('index.html').first)
    end

    it 'lists any collection, or several' do
      build(posts(1).merge(
        '_docs/x.md' => "---\ntitle: X\n---\n", '_notes/y.md' => "---\ntitle: Y\n---\n",
        'index.html' => page("enabled: true\ncollection: docs, notes, posts\nsort_field: title\nsort_reverse: false\n")
      ), 'collections' => { 'docs' => { 'output' => true }, 'notes' => { 'output' => false } })
      expect(titles(pages_of('index.html').first)).to eq(['Post 1', 'X', 'Y'])
    end

    it 'filters categories and tags needing every value, as jekyll-paginate-v2' do
      expect(list("category: news, tech\n")).to eq(%w[C])
      expect(list("tag: ruby\n")).to eq(%w[C A])
    end

    it "warns about jekyll-paginate-v2's missing filters, pointing to paginate:, and ignores them" do
      options = "tag_any: [go]\ncategory_none: tech\nlocale_any: fr\nwhere:\n  author: ann\nyear: 2023\n" \
                "date_from: 2024-01-02\ndate_to: 2024-01-03\n"
      warnings = logged { expect(list(options)).to eq(%w[D C A B]) }
      %w[tag_any category_none locale_any where year date_from date_to].each do |key|
        expect(warnings).to match(/index.html: unknown pagination option `#{key}` is ignored; use paginate: front matter/)
      end
    end

    it 'applies offset and filters before counting' do
      build(tagged.merge('index.html' => page("enabled: true\nper_page: 1\ntag: ruby\noffset: 1\n")))
      fields = pages_of('index.html').first.pager.to_liquid
      expect(fields.values_at('total_posts', 'total_pages')).to eq([1, 1])
      expect(titles(pages_of('index.html').first)).to eq(%w[A])
    end
  end

  describe 'sorting' do
    let(:items) do
      [post('2024-01-01', 'Item 10', "Weight: 1\n"), post('2024-01-02', 'Item 9', "Weight: 3\n"),
       post('2024-01-03', 'Élan', "Weight: 2\n"), post('2024-01-04', 'apple', '')].to_h
    end

    def sorted(options)
      build(items.merge('index.html' => page("enabled: true\n#{options}")))
      titles(pages_of('index.html').first)
    end

    it 'sorts by any field, whatever the case of its name' do
      expect(sorted("sort_field: weight\nsort_reverse: false\n")).to eq(['apple', 'Item 10', 'Élan', 'Item 9'])
    end

    it 'lists newest first by default' do
      expect(sorted('')).to eq(['apple', 'Élan', 'Item 9', 'Item 10'])
    end

    it 'reverses with sort_reverse' do
      expect(sorted("sort_reverse: false\n")).to eq(['Item 10', 'Item 9', 'Élan', 'apple'])
    end

    it 'sorts strings in natural, accent-aware order' do
      expect(sorted("sort_field: title\nsort_reverse: false\n")).to eq(['apple', 'Élan', 'Item 9', 'Item 10'])
    end

    it 'warns that sort_field: none is not an option of jekyll-paginate-v2' do
      warnings = logged { sorted("sort_field: none\n") }
      expect(warnings).to match(/index.html: sort_field: none is not a jekyll-paginate-v2 option; use paginate: front matter with sort: none/)
    end
  end

  describe "Jekyll's own rules" do
    it 'lists only published items: future, unpublished and drafts are left out' do
      build(
        posts(1).merge(
          [post('2099-01-01', 'Future'), post('2024-02-01', 'Unpublished', "published: false\n")].to_h,
          '_drafts/draft.md' => "---\ntitle: Draft\n---\n",
          '_docs/now.md' => "---\ntitle: Now\ndate: 2024-01-01\n---\n",
          '_docs/later.md' => "---\ntitle: Later\ndate: 2099-01-01\n---\n",
          'index.html' => page("enabled: true\ncollection: posts, docs\n")
        ),
        'collections' => { 'docs' => { 'output' => true } }
      )
      expect(titles(pages_of('index.html').first)).to contain_exactly('Post 1', 'Now')
    end

    it 'leaves hidden items out' do
      build(posts(2).merge([post('2024-03-01', 'Hidden', "hidden: true\n")].to_h, 'index.html' => page("enabled: true\n")))
      expect(titles(pages_of('index.html').first)).to eq(['Post 2', 'Post 1'])
    end
  end

  describe 'robustness' do
    it 'makes one empty page with a warning for an empty list' do
      warnings = logged { build('index.html' => page("enabled: true\n")) }
      expect(pages_of('index.html').map { |p| p.pager.to_liquid.values_at('total_pages', 'total_posts', 'posts') })
        .to eq([[1, 0, []]])
      expect(warnings).to match(/index.html: there is nothing to paginate/)
    end

    it 'warns about bad config instead of crashing' do
      warnings = logged do
        build(posts(2).merge(
          'a/index.html' => page("enabled: true\nper_page: lots\n"),
          'b/index.html' => page("enabled: true\ntrail: wide\ncategory: [~, 1]\ntag: [[x]]\n"),
          'c/index.html' => "---\npagination: yes\n---\n"
        ), 'pagination' => { 'colour' => 'red' })
      end
      expect(warnings).to match(/a.index.html: per_page must be a positive number, not "lots"/)
      expect(warnings).to match(/trail must be a map of before and after, not "wide"/)
      expect(warnings).to match(/_config.yml: unknown pagination option `colour` is ignored/)
    end

    it 'warns about a collection that does not exist' do
      warnings = logged { build(posts(1).merge('index.html' => page("enabled: true\ncollection: nope, posts\n"))) }
      expect(warnings).to match(/index.html: there is no collection "nope"/)
      expect(titles(pages_of('index.html').first)).to eq(['Post 1'])
    end

    it 'logs the options of a page with debug: true' do
      info = logged(:info) { build(posts(1).merge('index.html' => page("enabled: true\ndebug: true\n"))) }
      expect(info).to match(/index.html: .*"per_page" ?=> ?10/)
    end

    it 'warns once about an unknown option of a page, naming it' do
      warnings = logged { build(posts(1).merge('index.html' => page("enabled: true\nsortt: title\n"))) }
      expect(warnings.scan(/unknown pagination option `sortt`/).size).to eq(1)
    end

    it 'warns when paginate: is not a number or there is no index.html' do
      expect(logged { build(posts(1).merge('index.html' => "---\n---\n"), 'paginate' => 'many') })
        .to match(/paginate: many. is not a positive number/)
      expect(logged { build(posts(1).merge('about.html' => "---\n---\n"), 'paginate' => 2) })
        .to match(/no index.html/)
    end

    it 'leaves jekyll-paginate pages without posts alone, as jekyll-paginate does' do
      warnings = logged { build({ 'index.html' => "---\nlayout: list\n---\n" }, 'paginate' => 2) }
      expect(@built.site.pages.first.pager).to be_nil
      expect(warnings).to match(/no posts to paginate/)
    end

    it 'turns off for the whole site with pagination: enabled: false' do
      build(posts(2).merge('index.html' => page("enabled: true\nper_page: 1\n")), 'pagination' => { 'enabled' => false })
      expect(@built.site.pages.size).to eq(1)
    end
  end

  describe 'navigation' do
    it 'gives numbered pages around the current one with trail before and after' do
      build(posts(9).merge('index.html' => page("enabled: true\nper_page: 1\ntrail:\n  before: 1\n  after: 2\n", "title: T\n")))
      trail = pages_of('index.html')[4].pager.to_liquid['page_trail']
      expect(trail).to eq([4, 5, 6, 7].map { |n| { 'num' => n, 'path' => "/page#{n}/", 'title' => "T - page #{n}" } })
      expect(pages_of('index.html').first.pager.to_liquid['page_trail'].first).to eq('num' => 1, 'path' => '/', 'title' => 'T')
    end

    it 'has no trail without trail config' do
      build(posts(3).merge('index.html' => page("enabled: true\nper_page: 1\n")))
      expect(pages_of('index.html').map { |p| p.pager.to_liquid['page_trail'] }.uniq).to eq([nil])
    end
  end

  describe 'cache' do
    it 'keeps the cached results of pages with the same text apart' do
      build(posts(2).merge('index.md' => page("enabled: true\nper_page: 1\n", '', "Same text.\n")))
      processor = Jekyll::Spaceship::Manager.processors.find { |p| p.is_a?(Jekyll::Spaceship::PaginateProcessor) }
      first, second = pages_of('index.md')
      expect(processor.cache_dependency(first, :post_render)).not_to eq(processor.cache_dependency(second, :post_render))
      expect(Jekyll::Spaceship::Cache.page_key(first, :pre_render, 'Same'))
        .not_to eq(Jekyll::Spaceship::Cache.page_key(second, :pre_render, 'Same'))
    end

    it 'rebuilds list pages after a post is added' do
      files = posts(2).merge('_layouts/list.html' => LIST, 'index.md' => page("enabled: true\nper_page: 5\n", '', "Same.\n"))
      first = build_site(files, config: { 'title' => 'Site' })
      File.write(File.join(first.dir, '_posts/2024-02-01-new.md'), "---\ntitle: New\n---\nNew.\n")
      reset_spaceship_processors
      site = new_site(first.dir, 'title' => 'Site')
      site.process
      expect(File.read(File.join(first.dir, '_site/index.html'))).to include('<li>New</li>')
    ensure
      first&.cleanup
    end
  end
end
