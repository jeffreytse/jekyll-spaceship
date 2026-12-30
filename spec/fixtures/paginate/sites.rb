# frozen_string_literal: true

# Sites built by the golden compatibility specs (spec/integration/
# paginate_golden_spec.rb) and by generate.rb, which builds the same sites
# with jekyll-paginate or jekyll-paginate-v2 and records what they produced
# in golden/. Plain Ruby, no RSpec: generate.rb loads it without the suite.
module PaginateGolden
  THEMES = File.expand_path('themes', __dir__)

  # Every paginated page renders the vendored theme navigations, so the
  # golden output shows what each theme links to.
  LIST_LAYOUT = <<~HTML
    <html><head><title>{{ page.title }}</title></head><body>
    <ol id="items">{% for post in paginator.posts %}<li>{{ post.url }}</li>{% endfor %}</ol>
    <nav id="mm">{% include paginator.html %}</nav>
    <nav id="chirpy">{% include chirpy-post-paginator.html %}</nav>
    <nav id="bj">{% include beautiful-jekyll-pager.html %}</nav>
    <div id="minima">{% include minima-home-posts.html %}</div>
    {{ content }}
    </body></html>
  HTML

  def self.post(date, slug, front = {})
    front = { 'title' => slug.capitalize }.merge(front)
    yaml = front.map { |k, v| "#{k}: #{v}" }.join("\n")
    ["_posts/#{date}-#{slug}.md", "---\n#{yaml}\n---\nPost #{slug}.\n"]
  end

  # Seven listed posts (two share a date), one hidden and one in the future.
  POSTS = [
    post('2024-01-01', 'alpha', 'categories' => '[news]', 'tags' => '[ruby]', 'author' => 'ann'),
    post('2024-01-02', 'bravo', 'tags' => '[go]', 'author' => 'bob'),
    post('2024-01-03', 'charlie', 'categories' => '[news]', 'tags' => '[ruby, go]'),
    post('2024-01-04', 'delta', 'hidden' => true),
    post('2024-01-05', 'echo', 'categories' => '[news]', 'author' => 'ann'),
    post('2024-01-05', 'foxtrot', 'tags' => '[ruby]'),
    post('2024-01-06', 'golf', 'categories' => '[news, tech]'),
    post('2024-01-07', 'hotel', 'tags' => '[ruby]'),
    post('2099-01-01', 'future')
  ].to_h.freeze

  def self.page(front, body = "Body.\n")
    yaml = front.map { |k, v| "#{k}: #{v}" }.join("\n")
    "---\nlayout: list\n#{yaml}\n---\n#{body}"
  end

  V1 = {
    'v1-default' => {
      'config' => { 'paginate' => 2 },
      'files' => { 'index.html' => page('title' => 'Home'), 'about.md' => "---\ntitle: About\n---\nAbout.\n" }
    },
    'v1-custom-path-baseurl' => {
      'config' => { 'paginate' => 3, 'paginate_path' => '/blog/page:num/', 'baseurl' => '/sub' },
      'files' => { 'index.html' => "---\ntitle: Home\n---\nHome.\n", 'blog/index.html' => page('title' => 'Blog') }
    },
    'v1-pretty' => {
      'config' => { 'paginate' => 2, 'paginate_path' => '/page/:num/', 'permalink' => 'pretty' },
      'files' => { 'index.html' => page('title' => 'Home') }
    }
  }.freeze

  def self.v2(site, front, extra = {})
    {
      'config' => { 'title' => 'Golden', 'pagination' => { 'enabled' => true }.merge(site) }.merge(extra),
      'front' => front
    }
  end

  V2 = {
    # an untitled page with a trail
    'v2-basic' => v2(
      { 'per_page' => 2, 'sort_reverse' => true, 'trail' => { 'before' => 1, 'after' => 1 } },
      'index.html' => {}
    ),
    # page options override site options
    'v2-options' => v2(
      { 'per_page' => 5, 'sort_field' => 'date', 'sort_reverse' => true, 'title' => ':title - page :num of :max' },
      'blog/index.html' => {
        'title' => 'Blog', 'per_page' => 2, 'permalink' => '/p:num/', 'category' => 'news',
        'trail' => { 'before' => 2, 'after' => 0 }, 'limit' => 2
      },
      'tags/index.html' => { 'title' => 'Ruby', 'tag' => 'ruby', 'per_page' => 1, 'offset' => 1, 'sort_reverse' => true }
    ),
    # a collection, sorted by title, a custom index page and the deprecated title_suffix
    'v2-collection' => v2(
      { 'per_page' => 2, 'sort_reverse' => false },
      { 'recipes/index.html' => {
        'title' => 'Recipes', 'collection' => 'recipes', 'sort_field' => 'title',
        'indexpage' => 'list', 'extension' => 'html', 'permalink' => '/archive/:num/',
        'title_suffix' => ' (page :num)', 'debug' => true
      } },
      'collections' => { 'recipes' => { 'output' => true } }
    ),
    # the template's own permalink, baseurl, pretty permalinks; no
    # sort_reverse: jekyll-paginate-v2 lists oldest first (deviation #230)
    'v2-permalink-default-sort' => v2(
      { 'per_page' => 3 },
      { 'news.html' => { 'title' => 'News', 'permalink_front' => '/news/' } },
      'baseurl' => '/sub', 'permalink' => 'pretty'
    )
  }.freeze

  RECIPES = {
    '_recipes/apple.md' => "---\ntitle: Apple pie\norder: 3\n---\nA.\n",
    '_recipes/bread.md' => "---\ntitle: bread\norder: 1\n---\nB.\n",
    '_recipes/cake.md' => "---\ntitle: Cake\norder: 2\n---\nC.\n",
    '_recipes/dumpling.md' => "---\ntitle: Dumpling\nhidden: true\n---\nD.\n",
    '_recipes/eclair.md' => "---\ntitle: Eclair\n---\nE.\n"
  }.freeze

  # --- jekyll-paginate-v2's autopages ----------------------------------

  # Tags and categories with special characters, names that differ only
  # in case, and a tag and a category only hidden items have.
  AUTOPAGE_POSTS = [
    post('2024-01-08', 'india', 'categories' => '[Dev]', 'tags' => '[C++, R&D]'),
    post('2024-01-09', 'juliet', 'categories' => '[dev, Notícias]', 'tags' => '[Ruby, Paixão, 中文]'),
    post('2024-01-10', 'kilo', 'categories' => '[R&D Lab]', 'tags' => '[machine learning, C#, c++]'),
    post('2024-01-11', 'lima', 'hidden' => true, 'categories' => '[hidden-only]', 'tags' => '[secret]')
  ].to_h.freeze

  AUTOPAGE_RECIPES = {
    '_recipes/apple.md' => "---\ntitle: Apple pie\ndate: 2023-03-01\ntags: [Ruby]\n---\nA.\n",
    '_recipes/bread.md' => "---\ntitle: Bread\ndate: 2023-02-01\n---\nB.\n",
    '_recipes/cake.md' => "---\ntitle: Cake\ndate: 2023-01-01\nhidden: true\n---\nC.\n"
  }.freeze

  AUTOPAGE_DEFAULT_LAYOUT = "<html><head><title>{{ page.title }}</title></head><body>{{ content }}</body></html>\n"

  # A layout with its own pagination and autopages front matter, and the
  # theme navigations of LIST_LAYOUT
  AUTOPAGE_CATEGORY_LAYOUT = <<~HTML
    ---
    layout: default
    pagination:
      per_page: 1
      sort_field: title
      sort_reverse: false
    autopages:
      title: 'Topic :cat'
    ---
    <h1>{{ page.autopages.display_name }} ({{ page.pagination.category }})</h1>
    <ol id="items">{% for post in paginator.posts %}<li>{{ post.url }}</li>{% endfor %}</ol>
    <nav id="mm">{% include paginator.html %}</nav>
    <nav id="chirpy">{% include chirpy-post-paginator.html %}</nav>
    <nav id="bj">{% include beautiful-jekyll-pager.html %}</nav>
    <div id="minima">{% include minima-home-posts.html %}</div>
  HTML

  AUTOPAGES = {
    # jekyll-paginate-v2's example site (examples/03-tags): its layouts,
    # every kind, a trail, a collection and a paginated home page
    'autopages-v2-example' => v2(
      { 'per_page' => 2, 'permalink' => '/:num/', 'title' => ':title | :num of :max', 'sort_reverse' => true,
        'trail' => { 'before' => 1, 'after' => 1 } },
      { 'index.html' => { 'title' => 'Home' } },
      'collections' => { 'recipes' => { 'output' => true } },
      'autopages' => {
        'enabled' => true,
        'tags' => { 'layouts' => ['autopage_tags.html'], 'enabled' => true },
        'categories' => { 'layouts' => ['autopage_cat.html'], 'enabled' => true },
        'collections' => { 'layouts' => ['autopage_collection.html'], 'enabled' => true,
                           'slugify' => { 'mode' => 'ascii', 'cased' => true } }
      }
    ).merge('files' => AUTOPAGE_RECIPES, 'vendored_layouts' => true),
    # only categories configured, with a custom layout, title, permalink and
    # slug mode; baseurl and pretty permalinks
    'autopages-categories' => v2(
      { 'per_page' => 3 },
      {},
      'baseurl' => '/sub', 'permalink' => 'pretty',
      'autopages' => {
        'enabled' => true,
        'categories' => { 'permalink' => '/topics/:cat', 'slugify' => { 'mode' => 'default' }, 'silent' => true }
      }
    ).merge('files' => { '_layouts/autopage_category.html' => AUTOPAGE_CATEGORY_LAYOUT })
  }.freeze

  def self.yaml(value, indent = 0)
    pad = ' ' * indent
    value.map do |k, v|
      v.is_a?(Hash) ? "#{pad}#{k}:\n#{yaml(v, indent + 2)}" : "#{pad}#{k}: #{v.is_a?(String) ? v.inspect : v}"
    end.join("\n")
  end

  # name => { 'plugin', 'config', 'files' }
  def self.sites
    sites = V1.to_h { |name, site| [name, site.merge('plugin' => 'jekyll-paginate')] }
    V2.each do |name, site|
      files = site['front'].to_h do |path, front|
        front = front.dup
        permalink = front.delete('permalink_front')
        title = front.delete('title')
        head = { 'title' => title, 'permalink' => permalink }.compact
        pagination = yaml({ 'pagination' => { 'enabled' => true }.merge(front) })
        [path, "---\nlayout: list\n#{yaml(head)}\n#{pagination}\n---\nBody.\n".gsub("\n\n", "\n")]
      end
      files.merge!(RECIPES) if site['config'].key?('collections')
      sites[name] = { 'plugin' => 'jekyll-paginate-v2', 'config' => site['config'], 'files' => files }
    end
    AUTOPAGES.each { |name, site| sites[name] = autopages_site(site) }
    sites
  end

  def self.autopages_site(site)
    files = site['front'].to_h do |path, front|
      [path, page({ 'title' => front['title'], 'pagination' => '{ enabled: true }' }.compact)]
    end
    files.merge!(AUTOPAGE_POSTS).merge!('_layouts/default.html' => AUTOPAGE_DEFAULT_LAYOUT).merge!(site['files'])
    if site['vendored_layouts']
      files.merge!(Dir.glob('_layouts/*', base: THEMES).to_h { |f| [f, File.read(File.join(THEMES, f))] })
    end
    { 'plugin' => 'jekyll-paginate-v2', 'config' => site['config'], 'files' => files }
  end

  # Jekyll reads a folder's entries in the order the file system returns
  # them (sorted on APFS, hashed on ext4), so the order of site.pages, which
  # the specs compare, depends on the machine. Sites are built with sorted
  # entries, so the order recorded with the real plugins and the order
  # checked in CI are the same.
  module SortedEntries
    def entries(*args, **kwargs)
      list = super
      PaginateGolden.sorting ? list.sort : list
    end
  end
  Dir.singleton_class.prepend(SortedEntries)

  class << self
    attr_reader :sorting
  end

  def self.sorted_entries
    @sorting = true
    yield
  ensure
    @sorting = false
  end

  # All files of a site: its own, the posts, the layout and the themes.
  def self.files(site)
    themes = Dir.glob('_includes/*', base: THEMES).to_h { |f| [f, File.read(File.join(THEMES, f))] }
    { '_layouts/list.html' => LIST_LAYOUT }.merge(POSTS).merge(themes).merge(site['files'])
  end

  def self.config(site)
    { 'url' => 'https://example.com' }.merge(site['config'])
  end

  # What the specs compare: the written files, every page in site.pages
  # order, and for paginated pages their paginator and rendered output.
  # With jekyll-paginate-v2's config, also the page data it sets on them
  # (`autogen`, `pagination_info`, and the autopages' own).
  def self.dump(site)
    dest = site.dest
    files = Dir.glob('**/*', base: dest).select { |f| File.file?(File.join(dest, f)) }.sort
    v2 = v2?(site.config)
    { 'files' => files, 'pages' => site.pages.map { |page| page_entry(page, v2) } }
  end

  # A site with jekyll-paginate-v2's config
  def self.v2?(config)
    config.key?('pagination') || config.key?('autopages')
  end

  AUTOPAGE_DATA = %w[layout permalink autogen autopage autopages pagination_info].freeze

  def self.page_entry(page, v2 = false)
    entry = {
      'url' => page.url, 'name' => page.name, 'dir' => page.dir,
      'path' => page.path, 'title' => page.data['title']
    }
    if v2
      data = AUTOPAGE_DATA.to_h { |key| [key, plain(page.data[key])] }
      pagination = page.data['pagination']
      data['pagination'] = pagination.is_a?(Hash) ? pagination.slice('tag', 'category', 'collection') : nil
      entry['data'] = data
    end
    pager = page.respond_to?(:pager) ? page.pager : nil
    return entry unless pager

    entry['paginator'] = plain(pager.to_liquid)
    entry['output'] = page.output.to_s.gsub(/\s+/, ' ').strip
    entry
  end

  def self.plain(value)
    case value
    when Hash then value.to_h { |k, v| [k.to_s, plain(v)] }
    when Array then value.map { |v| plain(v) }
    when String, Numeric, NilClass, TrueClass, FalseClass then value
    when Jekyll::Document then value.url
    else
      liquid = value.to_liquid
      liquid.equal?(value) && !value.is_a?(Hash) ? value['url'] : plain(liquid)
    end
  end
end
