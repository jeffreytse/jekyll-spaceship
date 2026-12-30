# frozen_string_literal: true

# Grouping, group pages, overview pages, pages defined in config and the
# layout fallback (issue #192), one context per problem.
RSpec.describe 'pagination groups' do
  include SiteHelpers

  GROUP_LIST = <<~HTML
    <title>{{ page.title }}</title>
    <ol>{% for item in paginator.items %}<li>{{ item.title | default: item.name }}</li>{% endfor %}</ol>
    <p id="group">{{ paginator.group.name }}|{{ paginator.group.previous.name }}|{{ paginator.group.next.name }}</p>
    {{ content }}
  HTML

  def post(date, title, front = {})
    yaml = front.map { |k, v| "#{k}: #{v.is_a?(String) ? v : v.inspect}\n" }.join
    ["_posts/#{date}-#{title.downcase.tr(' ', '-')}.md", "---\ntitle: #{title}\n#{yaml}---\nText of #{title}.\n"]
  end

  def page(paginate, front = '', body = "Body.\n")
    "---\nlayout: list\n#{front}paginate:\n#{paginate.gsub(/^/, '  ')}---\n#{body}"
  end

  def build(files, config = {})
    @built = build_site({ '_layouts/list.html' => GROUP_LIST }.merge(files),
                        config: { 'title' => 'Site', 'permalink' => 'pretty' }.merge(config))
  end

  def page_at(url)
    @built.site.pages.find { |p| p.url == url }
  end

  def items_at(url)
    page_at(url).pager.posts.map { |item| item.is_a?(Hash) ? item['name'] : item.data['title'] }
  end

  def paginated_urls
    @built.site.pages.select(&:pager).map(&:url).sort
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

  TAGGED = [
    ['2024-01-01', 'Alpha', { 'tags' => %w[Ruby Go] }],
    ['2024-01-02', 'Bravo', { 'tags' => ['ruby '] }],
    ['2024-01-03', 'Charlie', { 'tags' => %w[Go] }],
    ['2024-01-04', 'Delta', { 'tags' => %w[RUBY] }]
  ].freeze

  def tagged
    TAGGED.to_h { |date, title, front| post(date, title, front) }
  end

  after { @built&.cleanup }

  describe 'one page set per tag' do
    it 'paginates each group like the list, under the page, and the page still lists every item' do
      build(tagged.merge('blog/index.md' => page("group: tags\nper_page: 2\n", "title: Blog\n")))
      expect(paginated_urls).to eq(%w[/blog/ /blog/page/2/ /blog/tags/go/ /blog/tags/ruby/ /blog/tags/ruby/page/2/])
      expect(items_at('/blog/')).to eq(%w[Delta Charlie])
      expect(items_at('/blog/tags/ruby/')).to eq(%w[Delta Bravo])
      expect(items_at('/blog/tags/ruby/page/2/')).to eq(%w[Alpha])
      expect(@built.html('blog/tags/go/index.html').css('li').map(&:text)).to eq(%w[Charlie Alpha])
    end
  end

  describe 'values: lists, trimmed, case folded, first spelling shown' do
    it 'puts an item in a group per value and names the group as first written, oldest item first' do
      build(tagged.merge('index.md' => page("group: tags\n")))
      expect(page_at('/tags/ruby/').data['title']).to eq('Ruby - Site')
      expect(items_at('/tags/ruby/')).to eq(%w[Delta Bravo Alpha])
    end

    it 'reads nested fields with dots' do
      build([post('2024-01-01', 'A', 'author' => '{ name: Ann Lee }')].to_h.merge('index.md' => page("group: author.name\n")))
      expect(items_at('/author-name/ann-lee/')).to eq(['A'])
    end
  end

  describe 'nested groups' do
    it 'gives /category/sub/ pages, each level nested in its parent' do
      files = [post('2024-01-01', 'A', 'category' => 'Books', 'sub' => 'Fiction'),
               post('2024-01-02', 'B', 'category' => 'Books', 'sub' => 'Poetry'),
               post('2024-01-03', 'C', 'category' => 'Music')].to_h
      build(files.merge('index.md' => page("group: [category, sub]\n")))
      expect(paginated_urls).to eq(%w[/ /category/books/ /category/books/fiction/ /category/books/poetry/ /category/music/])
      expect(items_at('/category/books/')).to eq(%w[B A])
      expect(page_at('/category/books/fiction/').data['title']).to eq('Fiction - Books - Site')
    end
  end

  describe 'date and letter groups' do
    it 'groups by year and month, newest first, under the page' do
      files = [post('2023-12-31', 'Old'), post('2024-05-01', 'May'), post('2024-05-09', 'May 2'), post('2024-06-01', 'June')].to_h
      build(files.merge('blog/index.md' => page("group: [{ on: date, by: year }, { on: date, by: month }]\noverview: true\n")))
      expect(items_at('/blog/')).to eq(%w[2024 2023])
      expect(items_at('/blog/2024/')).to eq(%w[2024-06 2024-05])
      expect(items_at('/blog/2024/05/')).to eq(['May 2', 'May'])
      expect(page_at('/blog/2023/12/')).not_to be_nil
    end

    it 'groups by first letter, accents removed, with other: for the rest' do
      files = [post('2024-01-01', 'apple'), post('2024-01-02', 'Été'), post('2024-01-03', '42 things')].to_h
      build(files.merge('az.md' => page("group: { on: title, by: letter, other: \"0-9\" }\nsort: title\n")))
      expect(paginated_urls).to eq(%w[/az/ /az/0-9/ /az/a/ /az/e/])
      expect(items_at('/az/e/')).to eq(['Été'])
    end
  end

  describe 'where: on group values' do
    it 'keeps only the groups whose value matches' do
      build(tagged.merge('index.md' => page("group: { on: tags, where: { none: [go] } }\n")))
      expect(paginated_urls).to eq(%w[/ /tags/ruby/])
    end
  end

  describe 'permalink and title patterns' do
    it 'use :group and :name, and :group1, :name1 for the levels above' do
      files = [post('2024-01-01', 'A', 'category' => 'Big Books', 'sub' => 'Short Fiction')].to_h
      build(files.merge('index.md' => page(<<~YAML)))
        group:
          - { on: category, permalink: "/shelf/:group/", title: "Shelf :name" }
          - { on: sub, permalink: "/shelf/:group1/:group.html", title: ":name (:name1)" }
      YAML
      expect(paginated_urls).to eq(%w[/ /shelf/big-books/ /shelf/big-books/short-fiction.html])
      expect(page_at('/shelf/big-books/short-fiction.html').data['title']).to eq('Short Fiction (Big Books)')
      expect(page_at('/shelf/big-books/').data['title']).to eq('Shelf Big Books')
    end

    it "doesn't repeat the page's own folder in default URLs" do
      build(tagged.merge('tags/index.md' => page("group: tags\n", "title: Tags\n")))
      expect(paginated_urls).to eq(%w[/tags/ /tags/go/ /tags/ruby/])
    end
  end

  describe 'slug collisions' do
    it 'gives values that slug the same unique URLs in first-seen order and names them in one warning' do
      files = [post('2024-01-01', 'A', 'tags' => ['C++']), post('2024-01-02', 'B', 'tags' => ['C#'])].to_h
      warnings = capture_warnings { build(files.merge('index.md' => page("group: tags\n"))) }
      expect(items_at('/tags/c/')).to eq(['A'])
      expect(items_at('/tags/c-2/')).to eq(['B'])
      expect(page_at('/tags/c-2/').data['title']).to eq('C# - Site')
      expect(warnings.grep(/same slug/).size).to eq(1)
      expect(warnings.grep(/same slug/).first).to include('index.md', 'C++ and C#', '`c`', '`c-2`')
    end
  end

  describe 'non-ASCII names and URL escaping' do
    it 'keeps readable Unicode slugs, escapes URLs and writes the files where the URLs say' do
      files = [post('2024-01-01', 'A', 'tags' => ['中文', 'C#', 'machine learning', 'Paixão'])].to_h
      build(files.merge('index.md' => page("group: tags\n")))
      urls = paginated_urls - ['/']
      expect(urls).to eq(%w[/tags/c/ /tags/machine-learning/ /tags/paix%C3%A3o/ /tags/%E4%B8%AD%E6%96%87/].sort)
      %w[tags/中文/index.html tags/c/index.html tags/machine-learning/index.html tags/paixão/index.html].each do |file|
        expect(File).to exist(File.join(@built.dir, '_site', file))
      end
      expect(page_at('/tags/%E4%B8%AD%E6%96%87/').data['title']).to eq('中文 - Site')
    end
  end

  describe 'empty groups' do
    it 'makes no page for a group whose items are all hidden' do
      files = [post('2024-01-01', 'A', 'tags' => ['shown']), post('2024-01-02', 'B', 'tags' => ['secret'], 'hidden' => true)].to_h
      build(files.merge('index.md' => page("group: tags\n")))
      expect(paginated_urls).to eq(%w[/ /tags/shown/])
    end
  end

  describe 'group order' do
    it 'sorts groups by name, natural and accent-aware, or as configured' do
      files = [post('2024-01-01', 'A', 'tags' => %w[v10 v9 Écho]), post('2024-01-02', 'B', 'tags' => %w[v10 delta])].to_h
      build(files.merge('index.md' => page("group: tags\noverview: true\n")))
      expect(items_at('/')).to eq(%w[delta Écho v9 v10])
      build(files.merge('index.md' => page("group: { on: tags, sort: -count }\noverview: true\n")))
      expect(items_at('/')).to eq(%w[v10 delta Écho v9])
    end
  end

  describe 'group navigation' do
    it 'gives paginator.group and paginator.groups, with the groups before and after, without the baseurl' do
      files = [post('2024-01-01', 'A', 'category' => 'Books', 'sub' => 'Fiction'),
               post('2024-01-02', 'B', 'category' => 'Books', 'sub' => 'Poetry'),
               post('2024-01-03', 'C', 'category' => 'Music')].to_h
      build(files.merge('index.md' => page("group: [category, sub]\n")), 'baseurl' => '/sub')
      group = page_at('/category/books/poetry/').pager.to_liquid['group']
      sibling = { 'name' => 'Fiction', 'slug' => 'fiction', 'url' => '/category/books/fiction/', 'count' => 1, 'level' => 2 }
      expect(group).to eq(
        'name' => 'Poetry', 'slug' => 'poetry', 'url' => '/category/books/poetry/', 'count' => 1, 'level' => 2,
        'previous' => sibling, 'next' => nil, 'first' => sibling,
        'last' => sibling.merge('name' => 'Poetry', 'slug' => 'poetry', 'url' => '/category/books/poetry/')
      )
      groups = page_at('/category/books/poetry/').pager.to_liquid['groups']
      expect(groups.map { |g| [g['name'], g['next'] && g['next']['name']] }).to eq([%w[Books Music], ['Poetry', nil]])
      expect(@built.html('category/books/index.html').at('#group').text).to eq('Books||Music')
      expect(page_at('/').pager.to_liquid.values_at('group', 'groups')).to eq([nil, []])
    end
  end

  describe 'overview pages' do
    it 'paginates the declaring page over its groups, with counts and URLs' do
      build(tagged.merge('tags/index.md' => page("group: tags\noverview: true\nper_page: 1\n", "title: Tags\n")))
      expect(page_at('/tags/').pager.posts).to eq([{ 'name' => 'Go', 'slug' => 'go', 'url' => '/tags/go/', 'count' => 2 }])
      expect(items_at('/tags/page/2/')).to eq(['Ruby'])
      expect(items_at('/tags/ruby/')).to eq(['Delta'])
    end

    it 'makes intermediate levels list their child groups' do
      files = [post('2024-01-01', 'A', 'category' => 'Books', 'sub' => 'Fiction'),
               post('2024-01-02', 'B', 'category' => 'Books', 'sub' => 'Poetry')].to_h
      build(files.merge('index.md' => page("group: [category, sub]\noverview: true\n")))
      expect(items_at('/')).to eq(['Books'])
      expect(items_at('/category/books/')).to eq(%w[Fiction Poetry])
      expect(items_at('/category/books/poetry/')).to eq(['B'])
    end
  end

  describe 'group pages only (index: false)' do
    it 'writes the group pages but not the declaring page' do
      build(tagged.merge('tags/index.md' => page("group: tags\nindex: false\nper_page: 2\n", "title: Tags\n")))
      expect(paginated_urls).to eq(%w[/tags/go/ /tags/ruby/ /tags/ruby/page/2/])
      expect(page_at('/tags/')).to be_nil
      expect(File.exist?(File.join(@built.dir, '_site/tags/index.html'))).to be(false)
      expect(items_at('/tags/ruby/')).to eq(%w[Delta Bravo])
    end

    it "leaves a hand-written page at the declaring page's URL alone, from a page defined in config" do
      config = { 'jekyll-spaceship' => { 'paginate-processor' => { 'pages' => [
        { 'permalink' => '/tags/', 'layout' => 'list', 'paginate' => { 'group' => 'tags', 'index' => false } }
      ] } } }
      build(tagged.merge('tags.md' => "---\npermalink: /tags/\n---\nMine.\n"), config)
      expect(@built.output('tags/index.html')).to include('Mine.')
      expect(items_at('/tags/go/')).to eq(%w[Charlie Alpha])
    end

    it 'warns that index: false needs group, and paginates the page' do
      warnings = capture_warnings { build(tagged.merge('index.md' => page("index: false\nper_page: 2\n"))) }
      expect(warnings.join("\n")).to include('index.md: index: false needs group; it is ignored')
      expect(paginated_urls).to eq(%w[/ /page/2/])
    end

    it 'names a value that is not true or false' do
      warnings = capture_warnings { build(tagged.merge('index.md' => page("group: tags\nindex: nope\n"))) }
      expect(warnings.join("\n")).to include('index must be true or false, not "nope"')
      expect(paginated_urls).to include('/')
    end
  end

  describe 'pages defined in config' do
    it 'makes paginated pages without a source file, equivalent to front matter ones' do
      config = { 'defaults' => [{ 'scope' => { 'path' => 'tags' }, 'values' => { 'author' => 'Ann' } }],
                 'jekyll-spaceship' => { 'paginate-processor' => { 'pages' => [
                   { 'permalink' => '/tags/', 'title' => 'Tags', 'layout' => 'list', 'content' => 'Intro {{ page.author }}.',
                     'description' => 'All tags', 'paginate' => { 'group' => 'tags', 'overview' => true } }
                 ] } } }
      build(tagged, config)
      expect(items_at('/tags/')).to eq(%w[Go Ruby])
      expect(page_at('/tags/').data['description']).to eq('All tags')
      expect(@built.output('tags/index.html')).to include('Intro Ann.', '<title>Tags</title>')
      expect(@built.html('tags/ruby/index.html').css('li').map(&:text)).to eq(%w[Delta Bravo Alpha])
    end

    it 'names bad entries and raises PaginateError when two would write the same file' do
      config = ->(pages) { { 'jekyll-spaceship' => { 'paginate-processor' => { 'pages' => pages } } } }
      warnings = capture_warnings { build(tagged, config.call([{ 'title' => 'No permalink' }, 'x'])) }
      expect(warnings.join("\n")).to include('needs a permalink', 'must be a map')
      @built.cleanup
      @built = nil
      expect { build(tagged.merge('tags.md' => "---\npermalink: /tags/\n---\n"), config.call([{ 'permalink' => '/tags/' }])) }
        .to raise_error(Jekyll::Spaceship::PaginateError, %r{tags/index\.html})
    end
  end

  describe 'works without layout files' do
    def config_page(front = {})
      { 'jekyll-spaceship' => { 'paginate-processor' => { 'pages' => [
        { 'permalink' => '/archive/', 'title' => 'Archive', 'content' => '<p>Intro.</p>' }.merge(front)
      ] } } }
    end

    it 'renders the built-in list inside the default layout when no layout is given' do
      build(tagged, config_page('paginate' => { 'per_page' => 2 }))
      html = @built.html('archive/index.html')
      expect(html.at('title').text).to eq('Archive')
      section = html.at('section[data-paginate-list]')
      expect(section.at('h1').text).to eq('Archive')
      expect(section.css('ol > li h2 a').map { |a| [a.text, a['href']] }).to eq([['Delta', '/2024/01/04/delta/'], ['Charlie', '/2024/01/03/charlie/']])
      expect(section.at('li time')['datetime']).to start_with('2024-01-04T')
      expect(section.at('li .spaceship-list-excerpt').text).to include('Text of Delta.')
      expect(section.at('nav.pagination')).not_to be_nil
      expect(@built.output('archive/index.html')).to include('<p>Intro.</p>')
      expect(html.at('style[data-spaceship="pagination"]').text).to include('.spaceship-list')
    end

    it 'uses a built-in page when the layout asked for is missing, or none is given without a default layout' do
      build(tagged, config_page('layout' => 'nope', 'paginate' => { 'group' => 'tags', 'overview' => true }))
      html = @built.html('archive/index.html')
      expect(html.at('html')['lang']).to eq('en')
      expect(html.at('body main section h1').text).to eq('Archive')
      expect(html.css('section ol li').map { |li| [li.at('a').text, li.at('a')['href'], li.at('.spaceship-list-count').text] })
        .to eq([['Go', '/archive/tags/go/', '2 items'], ['Ruby', '/archive/tags/ruby/', '3 items']])
      expect(@built.html('archive/tags/go/index.html').css('section li h2').map(&:text)).to eq(%w[Charlie Alpha])
      @built.cleanup
      build(tagged.merge('_alt/x.html' => ''), config_page.merge('layouts_dir' => '_alt'))
      expect(@built.html('archive/index.html').at('body main section h1').text).to eq('Archive')
    end

    it "always uses the site's own layout, and leaves the styles out with css: false" do
      build(tagged, config_page('layout' => 'list'))
      expect(@built.html('archive/index.html').at('section')).to be_nil
      expect(@built.html('archive/index.html').css('li').map(&:text)).to eq(%w[Delta Charlie Bravo Alpha])
      @built.cleanup
      config = config_page('paginate' => { 'per_page' => 1 })
      config['jekyll-spaceship']['paginate-processor']['css'] = false
      build(tagged, config)
      html = @built.html('archive/index.html')
      expect(html.at('section[data-paginate-list]')).not_to be_nil
      expect(html.at('style')).to be_nil
    end
  end

  describe 'built-in list styles' do
    def styles(css)
      config = { 'jekyll-spaceship' => { 'paginate-processor' => {
        'css' => css, 'pages' => [{ 'permalink' => '/archive/', 'title' => 'Archive' }]
      } } }
      build(tagged, config)
      @built.html('archive/index.html').at('style[data-spaceship="pagination"]').text
    end

    it 'are light by default, dark on their own background with css: { dark: true }, or as the system with auto' do
      light = styles(true)
      expect(light).to include('--spaceship-list-link:#0969da', 'min-height:2.75rem')
      expect(light).not_to include('#0d1117', 'prefers-color-scheme')
      @built.cleanup
      dark = styles('dark' => true)
      expect(dark).to include('--spaceship-list-background:#0d1117', '.spaceship-list{background:var(--spaceship-list-background)')
      expect(dark).not_to include('prefers-color-scheme')
      @built.cleanup
      expect(styles('dark' => 'auto')).to include('@media (prefers-color-scheme:dark){:root.spaceship-page,.spaceship-list{')
    end

    it "leave the page navigation's colours to its own styles" do
      css = styles('dark' => true)
      expect(css).not_to match(/\.spaceship-list a[{:]/)
      expect(css).to include('.spaceship-list-item-title a,.spaceship-list-group a{color:var(--spaceship-list-link)}')
    end
  end

  describe 'site defaults' do
    it 'apply to group pages and pages defined in config, from the processor config' do
      config = { 'jekyll-spaceship' => { 'paginate-processor' => {
        'defaults' => { 'per_page' => 1 }, 'pages' => [{ 'permalink' => '/tags/', 'paginate' => { 'group' => 'tags' } }]
      } } }
      build(tagged, config)
      expect(paginated_urls).to include('/tags/page/4/', '/tags/ruby/page/3/', '/tags/go/page/2/')
    end
  end

  describe 'the build cache' do
    it 'never gives two group pages the same cached output' do
      build(tagged.merge('index.md' => page("group: tags\n", '', "Same.\n")))
      processor = Jekyll::Spaceship::Manager.processors.find { |p| p.is_a?(Jekyll::Spaceship::PaginateProcessor) }
      keys = %w[/ /tags/go/ /tags/ruby/].map { |url| processor.cache_dependency(page_at(url), :post_render) }
      expect(keys.uniq.size).to eq(3)
    end

    it 'updates the group pages and the overview when a post or tag is added' do
      files = tagged.merge('_layouts/list.html' => GROUP_LIST, 'index.md' => page("group: tags\noverview: true\n"))
      first = build_site(files, config: { 'permalink' => 'pretty' })
      File.write(File.join(first.dir, '_posts/2024-02-01-new.md'), "---\ntitle: New\ntags: [Go, Zig]\n---\nNew.\n")
      reset_spaceship_processors
      new_site(first.dir, 'permalink' => 'pretty').process
      read = ->(path) { Nokogiri::HTML5(File.read(File.join(first.dir, '_site', path))) }
      expect(read.call('index.html').css('li').map(&:text)).to eq(%w[Go Ruby Zig])
      expect(read.call('tags/go/index.html').css('li').map(&:text)).to eq(%w[New Charlie Alpha])
      expect(read.call('tags/ruby/index.html').at('#group').text).to eq('Ruby|Go|Zig')
    ensure
      first&.cleanup
    end
  end

  describe 'collisions with existing pages' do
    it 'raises PaginateError when a group page would overwrite a page' do
      expect { build(tagged.merge('index.md' => page("group: tags\n"), 'tags/go.md' => "---\npermalink: /tags/go/\n---\n")) }
        .to raise_error(Jekyll::Spaceship::PaginateError, %r{tags/go/index\.html})
    end
  end
end
