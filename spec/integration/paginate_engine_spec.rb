# frozen_string_literal: true

require_relative '../fixtures/paginate/sites'

# The new pagination config (`paginate:` front matter), one context per
# problem of issue #191. The compatible configs are in paginate_spec.rb.
RSpec.describe 'pagination with the paginate: config' do
  include SiteHelpers

  NEW_LIST = <<~HTML
    <title>{{ page.title }}</title>
    <ol>{% for post in paginator.items %}<li>{{ post.title }}</li>{% endfor %}</ol>
    <p id="nav">{{ paginator.previous.url | relative_url }}|{{ paginator.next.url | relative_url }}</p>
    {{ content }}
  HTML

  def post(date, title, front = '')
    ["_posts/#{date}-#{title.downcase.tr(' ', '-')}.md", "---\ntitle: #{title}\n#{front}---\nText.\n"]
  end

  def posts(count)
    (1..count).to_h { |n| post(format('2024-01-%02d', n), "Post #{n}") }
  end

  def page(paginate, front = '', body = "Body.\n")
    "---\nlayout: list\n#{front}paginate:#{paginate.include?("\n") ? "\n#{paginate.gsub(/^/, '  ')}" : " #{paginate}\n"}---\n#{body}"
  end

  def build(files, config = {})
    @built = build_site({ '_layouts/list.html' => NEW_LIST }.merge(files), config: { 'title' => 'Site' }.merge(config))
  end

  def pages_of(source)
    @built.site.pages.select do |p|
      p.pager && [p.path, (p.source_page.path if p.respond_to?(:source_page))].include?(source)
    end.sort_by { |p| p.pager.page }
  end

  def titles(page)
    page.pager.posts.map { |p| p.data['title'] }
  end

  def fields(page)
    page.pager.to_liquid
  end

  after { @built&.cleanup }

  describe 'one-line pagination on any page' do
    it 'paginates posts on a page with paginate: posts, newest first, 10 per page' do
      build(posts(12).merge('index.md' => page('posts')))
      first, second = pages_of('index.md')
      expect(titles(first)).to eq((3..12).map { |n| "Post #{n}" }.reverse)
      expect(titles(second)).to eq(['Post 2', 'Post 1'])
      expect(@built.html('page/2.html').css('li').map(&:text)).to eq(['Post 2', 'Post 1'])
    end

    it 'takes a map of options in front matter' do
      build(posts(5).merge('index.md' => page("collections: posts\nper_page: 2\nsort: title\ntitle: ':title (:num of :max)'\n", "title: Blog\n")))
      expect(pages_of('index.md').map { |p| [p.data['title'], titles(p)] }).to eq(
        [['Blog', ['Post 1', 'Post 2']], ['Blog (2 of 3)', ['Post 3', 'Post 4']], ['Blog (3 of 3)', ['Post 5']]]
      )
    end

    it 'paginates Markdown and HTML pages in any folder' do
      build(posts(3).merge('docs/list.md' => page("per_page: 2\n", '', "Some **bold**.\n"),
                           'archive/all.html' => page("per_page: 1\n")))
      expect(pages_of('docs/list.md').map(&:url)).to eq(['/docs/list.html', '/docs/list/page/2.html'])
      expect(@built.output('docs/list/page/2.html')).to include('<strong>bold</strong>')
      expect(pages_of('archive/all.html').map(&:url)).to eq(['/archive/all.html', '/archive/all/page/2.html', '/archive/all/page/3.html'])
    end

    it 'lists any collection, or several' do
      build(posts(1).merge('_docs/x.md' => "---\ntitle: X\n---\n", '_notes/y.md' => "---\ntitle: Y\n---\n",
                           'index.md' => page("collections: [docs, notes, posts]\nsort: title\n")),
            'collections' => { 'docs' => { 'output' => true }, 'notes' => { 'output' => false } })
      expect(titles(pages_of('index.md').first)).to eq(['Post 1', 'X', 'Y'])
    end
  end

  describe 'site defaults in the processor config; paginate: in _config.yml is only a number' do
    def defaults(values)
      { 'jekyll-spaceship' => { 'paginate-processor' => { 'defaults' => values } } }
    end

    it 'takes the defaults of every page from jekyll-spaceship: paginate-processor: defaults:' do
      build(posts(5).merge('index.md' => page('posts'), 'b/index.md' => page("per_page: 4\n")), defaults('per_page' => 2))
      expect(pages_of('index.md').size).to eq(3)
      expect(pages_of('b/index.md').size).to eq(2)
    end

    it 'paginates nothing with defaults alone' do
      build(posts(5).merge('index.html' => "---\nlayout: list\n---\n"), defaults('per_page' => 2))
      expect(@built.site.pages.map(&:url)).to eq(['/'])
    end

    it "keeps paginate: as a number for jekyll-paginate's config" do
      build(posts(3).merge('index.html' => "---\nlayout: list\n---\n"), 'paginate' => 2)
      expect(@built.site.pages.map(&:url)).to eq(['/', '/page2/'])
    end

    it 'warns once about paginate: as a map, saying where defaults go, and ignores it' do
      warnings = logged do
        build(posts(5).merge('index.md' => page('posts'), 'about.md' => "---\n---\n[{{ site.paginate }}]\n"),
              'paginate' => { 'per_page' => 2 })
      end
      expect(warnings.scan(/paginate: in _config.yml must be a number/).size).to eq(1)
      expect(warnings).to match(/defaults of paginate: front matter go under jekyll-spaceship: paginate-processor: defaults:/)
      expect(pages_of('index.md').size).to eq(1)
      expect(@built.output('about.html')).to include('[]')
    end

    it 'checks the defaults once per build, naming _config.yml, and each page only for its own options' do
      warnings = logged do
        build(posts(3).merge('a.md' => page('posts'), 'b.md' => page("per_page: 1\n")),
              defaults('per_page' => 'lots', 'sort' => 5, 'colour' => 1))
      end
      expect(warnings.scan(/per_page must be a positive number/).size).to eq(1)
      expect(warnings).to match(/_config.yml \(jekyll-spaceship: paginate-processor: defaults\): per_page must be a positive number or a list of them, not "lots"/)
      expect(warnings.scan(/sort must be a field/).size).to eq(1)
      expect(warnings.scan(/unknown paginate options `colour`/).size).to eq(1)
      expect(warnings).not_to match(/[ab].md: (per_page|sort)/)
      expect(pages_of('a.md').size).to eq(1)
      expect(pages_of('b.md').size).to eq(3)
    end
  end

  describe 'later pages' do
    it "copy the page's nested front matter, so changing a copy leaves the page as it is" do
      build(posts(3).merge('index.md' => page("per_page: 1\n", "meta:\n  tags: [a]\n  info: { note: hi }\n")))
      first, second = pages_of('index.md')
      second.data['meta']['tags'] << 'b'
      second.data['meta']['info']['note'] << '!'
      second.data['meta']['extra'] = true
      expect(first.data['meta']).to eq('tags' => ['a'], 'info' => { 'note' => 'hi' })
      expect(pages_of('index.md').last.data['meta']).to eq('tags' => ['a'], 'info' => { 'note' => 'hi' })
    end
  end

  describe 'items with pagination front matter' do
    def tagged_posts
      posts(2).merge([post('2024-02-01', 'Own key', "pagination: { label: mine }\n"),
                      post('2024-02-02', 'Legacy template', "pagination: { enabled: true }\n"),
                      post('2024-02-03', 'New template', "paginate: true\n")].to_h)
    end

    it 'lists an item whose pagination: is not a template, and leaves out pagination templates' do
      build(tagged_posts.merge('index.md' => page('posts')))
      expect(titles(pages_of('index.md').first)).to eq(['Own key', 'Post 2', 'Post 1'])
    end

    it "leaves out every item with pagination: in jekyll-paginate-v2's config, as it does" do
      legacy = "---\nlayout: list\npagination:\n  enabled: true\n---\n"
      build(tagged_posts.merge('index.html' => legacy))
      expect(titles(pages_of('index.html').first)).to eq(['New template', 'Post 2', 'Post 1'])
    end
  end

  describe 'bad group, overview and stable defaults' do
    def defaults(values)
      { 'jekyll-spaceship' => { 'paginate-processor' => { 'defaults' => values } } }
    end

    it 'warns of each once, naming _config.yml, however many pages use them' do
      warnings = logged do
        build(posts(3).merge('a.md' => page('posts'), 'b.md' => page("per_page: 1\n")),
              defaults('group' => { 'on' => 'tags', 'by' => 'week' }, 'overview' => 'yes', 'stable' => true,
                       'permalink' => 'p/:num-of-:max/'))
      end
      expect(warnings.scan(/group: by must be year, month, day or letter/).size).to eq(1)
      expect(warnings).to match(/_config.yml \(jekyll-spaceship: paginate-processor: defaults\): group: by must be/)
      expect(warnings.scan(/overview must be true or false/).size).to eq(1)
      expect(warnings.scan(/:max \(the number of pages\)/).size).to eq(1)
      expect(warnings).not_to match(/[ab].md: (group|overview|permalink)/)
    end

    it "still warns of a page's own bad value on that page" do
      warnings = logged { build(posts(3).merge('a.md' => page("group: { on: tags, by: week }\n"))) }
      expect(warnings).to match(/a.md: group: by must be year, month, day or letter/)
    end
  end

  describe 'the new config and the compatible ones on one page' do
    it "warns once and uses paginate: over the page's pagination: front matter" do
      warnings = logged do
        build(posts(3).merge('blog/index.md' => page("per_page: 2\n", "pagination:\n  enabled: true\n  per_page: 1\n")))
      end
      expect(pages_of('blog/index.md').map(&:url)).to eq(['/blog/', '/blog/page/2.html'])
      expect(warnings.scan(/blog.index.md uses paginate: and pagination: front matter; paginate: applies/).size).to eq(1)
    end

    it "leaves the page's pagination: front matter, jekyll-paginate-v2's config, as it is" do
      v2 = "pagination:\n  enabled: true\n  per_page: 1\n  collection: posts\n"
      warnings = logged { build(posts(3).merge('blog/index.md' => page("per_page: 2\n", v2))) }
      expect(warnings).to match(/blog.index.md uses paginate: and pagination: front matter; paginate: applies/)
      expect(pages_of('blog/index.md').map { |p| p.data['pagination'] })
        .to all(eq('enabled' => true, 'per_page' => 1, 'collection' => 'posts'))
    end

    it "warns once and uses paginate: over jekyll-paginate's config for its index.html" do
      warnings = logged { build(posts(3).merge('index.html' => page("per_page: 3\n")), 'paginate' => 1) }
      expect(pages_of('index.html').map(&:url)).to eq(['/'])
      expect(warnings.scan(/index.html uses paginate: front matter; .paginate: 1. in _config.yml does not apply to it/).size).to eq(1)
    end
  end

  describe 'bad config' do
    it 'warns once about unknown keys, naming each, and about bad values with the page, without failing' do
      warnings = logged do
        build(posts(3).merge(
          'a.md' => page("per_page: lots\ncolour: red\nsortt: title\n"),
          'b.md' => page("where: { title: '/[/' }\nsort: 5\n"),
          'c.md' => page('42'),
          'd.md' => page("collections: nope\n")
        ), 'jekyll-spaceship' => { 'paginate-processor' => { 'defaults' => { 'widht' => 1 } } })
      end
      expect(warnings.scan(/a.md: unknown paginate options `colour`, `sortt` are ignored/).size).to eq(1)
      expect(warnings).to match(/a.md: per_page must be a positive number or a list of them, not "lots"/)
      expect(warnings).to match(%r{b.md: where: title: bad regular expression /\[/})
      expect(warnings).to match(/b.md: sort must be a field/)
      expect(warnings).to match(/c.md: paginate must be a collection name or a map of options, not 42/)
      expect(warnings).to match(/d.md: there is no collection "nope"/)
      expect(warnings).to match(/_config.yml \(jekyll-spaceship: paginate-processor: defaults\): unknown paginate options `widht` are ignored/)
      expect(pages_of('a.md').size).to eq(1)
      expect(pages_of('c.md')).to eq([])
    end
  end

  describe 'clean URLs' do
    {
      'pretty' => ['/blog/', '/blog/page/2/', 'blog/page/2/index.html'],
      'date' => ['/blog/', '/blog/page/2.html', 'blog/page/2.html'],
      '/:categories/:title' => ['/blog/', '/blog/page/2', 'blog/page/2.html']
    }.each do |style, (first, second, file)|
      it "keeps page 1 at the page's URL and nests later pages in the #{style} style, with the baseurl" do
        build(posts(3).merge('blog/index.md' => page("per_page: 2\n")), 'permalink' => style, 'baseurl' => '/sub')
        expect(pages_of('blog/index.md').map(&:url)).to eq([first, second])
        expect(@built.html(file).at('#nav').text).to eq("/sub#{first}|")
        expect(@built.html('blog/index.html').at('#nav').text).to eq("|/sub#{second}")
      end
    end

    it 'nests later pages under a page with an extension' do
      build(posts(3).merge('blog.md' => page("per_page: 2\n")), 'permalink' => 'pretty')
      expect(pages_of('blog.md').map(&:url)).to eq(['/blog/', '/blog/page/2/'])
      build(posts(3).merge('blog.md' => page("per_page: 2\n")))
      expect(pages_of('blog.md').map(&:url)).to eq(['/blog.html', '/blog/page/2.html'])
    end

    it 'takes a permalink relative to the page, or absolute, with :num and :max' do
      build(posts(3).merge('blog/index.md' => page("per_page: 1\npermalink: p/:num-of-:max/\n")))
      expect(pages_of('blog/index.md').map(&:url)).to eq(['/blog/', '/blog/p/2-of-3/', '/blog/p/3-of-3/'])
      build(posts(3).merge('blog/index.md' => page("per_page: 2\npermalink: /archive/:num\n")), 'permalink' => 'pretty')
      expect(pages_of('blog/index.md').map(&:url)).to eq(['/blog/', '/archive/2/'])
    end

    it 'fills in every :num of a permalink' do
      build(posts(2).merge('blog/index.md' => page("per_page: 1\npermalink: p:num/:num/\n")))
      expect(pages_of('blog/index.md').map(&:url)).to eq(['/blog/', '/blog/p2/2/'])
    end

    it 'raises an error when a later page would overwrite another file' do
      expect do
        build(posts(3).merge('index.md' => page("per_page: 1\n"), 'page/2.md' => "---\n---\n"))
      end.to raise_error(Jekyll::Spaceship::PaginateError, %r{page 2 of index.md and page/2.md would both be written to /page/2.html})
    end

    # a later generator of another plugin
    collider = Class.new(Jekyll::Generator) do
      priority :low

      def generate(site)
        return unless site.config['add_colliding_page']

        site.pages << Jekyll::PageWithoutAFile.new(site, site.source, 'page', '2.html').tap { |p| p.content = 'x' }
      end
    end
    define_method(:collider) { collider }

    it "raises an error when a page another plugin's generator adds would be overwritten" do
      expect(collider.priority).to eq(:low)
      expect do
        build(posts(3).merge('index.md' => page("per_page: 1\n")), 'add_colliding_page' => true)
      end.to raise_error(Jekyll::Spaceship::PaginateError, %r{page/2.html and page 2 of index.md would both be written to /page/2.html})
    end
  end

  describe 'where' do
    let(:items) do
      [post('2024-01-01', 'A', "tags: [ruby]\ncategories: [news]\nauthor: { name: Ann }\nweight: 3\n"),
       post('2023-06-02', 'B', "tags: [go]\nauthor: { name: Bob }\nweight: 1\nimage: b.png\n"),
       post('2024-01-03', 'C', "tags: [ruby, go]\ncategories: [news, tech]\nweight: 5\n"),
       post('2024-01-04', 'Release 2', "categories: [tech]\npinned: true\n")].to_h
    end

    def list(where)
      build(items.merge('index.md' => page("sort: title\nwhere:\n#{where.gsub(/^/, '  ')}")))
      titles(pages_of('index.md').first)
    end

    it 'filters with values, lists, regular expressions, presence, ranges, groups and nested fields' do
      expect(list("categories: news\n")).to eq(%w[A C])
      expect(list("tags: { all: [ruby, go] }\n")).to eq(%w[C])
      expect(list("tags: { none: [go] }\n")).to eq(['A', 'Release 2'])
      expect(list("title: /^release \\d/i\n")).to eq(['Release 2'])
      expect(list("image: { exists: true }\n")).to eq(%w[B])
      expect(list("weight: { min: 2, max: 5 }\n")).to eq(%w[A C])
      expect(list("date: { min: 2024-01-02 }\n")).to eq(['C', 'Release 2'])
      expect(list("author.name: bob\n")).to eq(%w[B])
      expect(list("or:\n  - author: { name: Ann }\n  - weight: { max: 1 }\n")).to eq(%w[A B])
      expect(list("or:\n  - categories: tech\n  - tags: go\npinned: { none: [true] }\n")).to eq(%w[B C])
      expect(list("include: { exists: true }\n")).to eq([])
    end

    describe 'category and tag, as Jekyll collects them into categories and tags' do
      let(:items) do
        [post('2024-01-01', 'Listed', "categories: [news, x]\ntags: [ruby, x]\n"),
         post('2024-01-02', 'Singular', "category: news\ntag: ruby\n"),
         ['news/_posts/2024-01-03-folder.md', "---\ntitle: Folder\n---\n"],
         post('2024-01-04', 'Other', "categories: [tech]\ntags: [go]\n")].to_h
      end

      it 'matches categories with category, and tags with tag' do
        expect(list("category: news\n")).to eq(%w[Folder Listed Singular])
        expect(list("tag: ruby\n")).to eq(%w[Listed Singular])
        expect(list("category: { none: [news] }\n")).to eq(%w[Other])
        expect(list("categories: news\n")).to eq(%w[Folder Listed Singular])
      end
    end

    it 'counts only the items left' do
      build(items.merge('index.md' => page("per_page: 1\nwhere: { tags: ruby }\n")))
      expect(fields(pages_of('index.md').first).values_at('total_items', 'total_pages')).to eq([2, 2])
    end
  end

  describe 'dates' do
    it 'reads a string as a date only in date operations, and only in ISO 8601 form' do
      files = {
        '_docs/a.md' => "---\ntitle: A\npublished_on: '2024-03-01'\ncode: '2024-03-01'\n---\n",
        '_docs/b.md' => "---\ntitle: B\npublished_on: March 2, 2024\n---\n",
        '_docs/c.md' => "---\ntitle: C\npublished_on: 2024-03-05\n---\n"
      }
      build(files.merge('index.md' => page("collections: docs\nsort: title\nwhere: { published_on: { min: 2024-03-01 } }\n")),
            'collections' => { 'docs' => { 'output' => false } })
      expect(titles(pages_of('index.md').first)).to eq(%w[A C])
      build(files.merge('index.md' => page("collections: docs\nwhere: { code: '2024-03-01' }\n")),
            'collections' => { 'docs' => { 'output' => false } })
      expect(titles(pages_of('index.md').first)).to eq(%w[A])
    end
  end

  describe 'sort' do
    let(:items) do
      [post('2024-01-01', 'Item 10', "pinned: true\n"), post('2024-01-02', 'Item 9', ''),
       post('2024-01-03', 'Élan', "pinned: true\n"), post('2024-01-03', 'apple', '')].to_h
    end

    def sorted(sort)
      build(items.merge('index.md' => page("sort: #{sort}\n")))
      titles(pages_of('index.md').first)
    end

    it 'sorts by several fields, - for descending, stable, natural and accent-aware, empty values last' do
      expect(sorted('[-pinned, title]')).to eq(['Élan', 'Item 10', 'apple', 'Item 9'])
      expect(sorted('title')).to eq(['apple', 'Élan', 'Item 9', 'Item 10'])
      expect(sorted('[pinned, -date]')).to eq(['Élan', 'Item 10', 'apple', 'Item 9'])
      expect(sorted('{ by: pinned, empty: first }').first(2)).to eq(['Item 9', 'apple'])
    end

    it "keeps a collection's manual order with sort: none" do
      skip 'collection order needs Jekyll 4' if Jekyll::VERSION.start_with?('3')
      build({ '_docs/a.md' => "---\ntitle: A\n---\n", '_docs/b.md' => "---\ntitle: B\n---\n",
              '_docs/c.md' => "---\ntitle: C\n---\n", 'index.md' => page("collections: docs\nsort: none\n") },
            'collections' => { 'docs' => { 'output' => true, 'order' => %w[c.md a.md b.md] } })
      expect(titles(pages_of('index.md').first)).to eq(%w[C A B])
    end
  end

  describe 'a different first-page size' do
    it 'puts per_page[0] items on page 1 and the next sizes on later pages, with counts and trail right' do
      build(posts(12).merge('index.md' => page("per_page: [5, 4]\nsort: date\n")))
      pages = pages_of('index.md')
      expect(pages.map { |p| titles(p).size }).to eq([5, 4, 3])
      expect(titles(pages[1]).first).to eq('Post 6')
      expect(pages.map { |p| fields(p).values_at('per_page', 'total_items', 'total_pages') }).to eq([[5, 12, 3], [4, 12, 3], [4, 12, 3]])
      expect(fields(pages[2])['pages'].map { |t| t['num'] }).to eq([1, 2, 3])
    end
  end

  describe "Jekyll's own rules" do
    it 'lists only published items, without future ones, drafts and hidden: true' do
      build(posts(1).merge(
        [post('2099-01-01', 'Future'), post('2024-02-01', 'Unpublished', "published: false\n"),
         post('2024-03-01', 'Hidden', "hidden: true\n")].to_h,
        '_drafts/draft.md' => "---\ntitle: Draft\n---\n",
        'index.md' => page('posts')
      ))
      expect(titles(pages_of('index.md').first)).to eq(['Post 1'])
    end
  end

  describe 'generated pages' do
    it 'record the source page, the page number and the mode in page.paginated, and have meaningful names' do
      build(posts(3).merge('blog/index.md' => page("per_page: 1\n", '', "{{ page.paginated.source }} {{ page.paginated.page }} {{ page.paginated.mode }}\n")))
      pages = pages_of('blog/index.md')
      expect(pages.map { |p| p.data['paginated'] }).to eq(
        [1, 2, 3].map { |n| { 'source' => '/blog/', 'page' => n, 'total_pages' => 3, 'mode' => 'paginate' } }
      )
      expect(pages.map(&:path)).to eq(['blog/index.md', 'blog/index-page-2.md', 'blog/index-page-3.md'])
      expect(@built.output('blog/page/2.html')).to include('/blog/ 2 paginate')
    end

    it 'are added by the generator that runs before other plugins' do
      generator = Jekyll::Spaceship::Paginate::Generator
      expect(Jekyll::Plugin::PRIORITIES[generator.priority]).to be > Jekyll::Plugin::PRIORITIES[:normal]
    end
  end

  describe 'the paginator object' do
    it 'has clear names, and the names of the compatible configs' do
      build(posts(5).merge('blog/index.md' => page("per_page: 2\n")), 'permalink' => 'pretty', 'baseurl' => '/sub')
      f = fields(pages_of('blog/index.md')[1])
      expect(f.values_at('page', 'per_page', 'total_items', 'total_pages', 'url')).to eq([2, 2, 5, 3, '/blog/page/2/'])
      expect(f.values_at('first', 'previous', 'next', 'last').map { |l| l['url'] })
        .to eq(['/blog/', '/blog/', '/blog/page/3/', '/blog/page/3/'])
      expect(f.values_at('previous_page', 'previous_page_path', 'next_page', 'next_page_path', 'first_page_path', 'last_page_path'))
        .to eq([1, '/blog/', 3, '/blog/page/3/', '/blog/', '/blog/page/3/'])
      expect(f['posts']).to equal(f['items'])
      expect(f['total_posts']).to eq(5)
    end

    it 'gives every URL without the baseurl, like page.url, for relative_url' do
      build(posts(3).merge('index.md' => page("per_page: 1\n", '', "{{ paginator.url }} {{ paginator.next.url | relative_url }}\n")),
            'baseurl' => '/sub', 'permalink' => 'pretty')
      urls = fields(pages_of('index.md')[1]).values_at('url', 'first', 'last').map { |v| v.is_a?(Hash) ? v['url'] : v }
      expect(urls).to eq(['/page/2/', '/', '/page/3/'])
      expect(@built.output('index.html')).to include('/ /sub/page/2/')
    end
  end

  describe 'the build cache' do
    it 'updates the list when a post is added' do
      files = posts(2).merge('_layouts/list.html' => NEW_LIST, 'index.md' => page("per_page: 5\n", '', "Same.\n"))
      first = build_site(files, config: { 'title' => 'Site' })
      File.write(File.join(first.dir, '_posts/2024-02-01-new.md'), "---\ntitle: New\n---\nNew.\n")
      reset_spaceship_processors
      site = new_site(first.dir, 'title' => 'Site')
      site.process
      expect(File.read(File.join(first.dir, '_site/index.html'))).to include('<li>New</li>')
    ensure
      first&.cleanup
    end

    it 'takes the cache fingerprint of the site config as written, not with the swapped site.paginate' do
      cache = Jekyll::Spaceship::Cache
      build(posts(2).merge('index.md' => page("per_page: 1\n")))
      site = @built.site
      cache.class_variable_set(:@@fingerprint, nil)
      Jekyll::Spaceship::Paginate::Themes.enter(pages_of('index.md').last)
      expect(site.config['paginate']).to eq(1)
      during = cache.fingerprint(site)
      Jekyll::Spaceship::Paginate::Themes.restore(site)
      cache.class_variable_set(:@@fingerprint, nil)
      expect(cache.fingerprint(site)).to eq(during)
    end

    it 'never gives two pages the same cached output' do
      build(posts(2).merge('index.md' => page("per_page: 1\n", '', "Same text.\n")))
      processor = Jekyll::Spaceship::Manager.processors.find { |p| p.is_a?(Jekyll::Spaceship::PaginateProcessor) }
      first, second = pages_of('index.md')
      expect(processor.cache_dependency(first, :post_render)).not_to eq(processor.cache_dependency(second, :post_render))
      expect(@built.html('index.html').css('li').map(&:text)).to eq(['Post 2'])
      expect(@built.html('page/2.html').css('li').map(&:text)).to eq(['Post 1'])
    end
  end
end
