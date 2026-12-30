# frozen_string_literal: true

# jekyll-paginate-v2's autopages, translated to grouping (issue #189), one
# context per problem. What the real plugin produced is compared in
# paginate_golden_spec.rb.
RSpec.describe 'pagination autopages (jekyll-paginate-v2 autopages:)' do
  include SiteHelpers

  AUTOPAGE_LAYOUT = <<~HTML
    <title>{{ page.title }}</title>
    <h1>{{ page.autopages.display_name }}</h1>
    <ol>{% for post in paginator.posts %}<li>{{ post.title }}</li>{% endfor %}</ol>
  HTML

  def post(date, title, front = {})
    yaml = front.map { |k, v| "#{k}: #{v.is_a?(String) ? v : v.inspect}\n" }.join
    ["_posts/#{date}-#{title.downcase.tr(' ', '-')}.md", "---\ntitle: #{title}\n#{yaml}---\nText.\n"]
  end

  def posts
    [post('2024-01-01', 'Alpha', 'tags' => ['Ruby', 'C++'], 'categories' => ['News']),
     post('2024-01-02', 'Bravo', 'tags' => ['ruby ', 'C#'], 'categories' => ['news']),
     post('2024-01-03', 'Charlie', 'tags' => ['RUBY', '中文', 'machine learning']),
     post('2024-01-04', 'Delta', 'tags' => ['secret'], 'hidden' => true)].to_h
  end

  def layouts(names = %w[autopage_tags autopage_category autopage_collection])
    names.to_h { |name| ["_layouts/#{name}.html", AUTOPAGE_LAYOUT] }
  end

  def build(files, autopages, config = {})
    @built = build_site(posts.merge(files),
                        config: { 'title' => 'Site', 'autopages' => { 'enabled' => true }.merge(autopages) }.merge(config))
  end

  def urls
    @built.site.pages.map(&:url)
  end

  def page_at(url)
    @built.site.pages.find { |p| p.url == url }
  end

  def titles_at(url)
    page_at(url).pager.posts.map { |p| p.data['title'] }
  end

  after { @built&.cleanup }

  describe 'names with special characters' do
    it 'get escaped URLs, files where the name says, and the name as written for display' do
      build(layouts(%w[autopage_tags]), 'tags' => {})
      expect(urls).to include('/tag/c++/index.html', '/tag/c%23/index.html', '/tag/%E4%B8%AD%E6%96%87/index.html',
                              '/tag/machine%20learning/index.html')
      expect(@built.html('tag/c#/index.html').at('h1').text).to eq('C#')
      expect(@built.html('tag/中文/index.html').at('title').text).to eq('Posts tagged with 中文')
      expect(page_at('/tag/c%23/index.html').pager.to_liquid['page_path']).to eq('/tag/c%23/')
    end

    it 'can be slugified, values with the same slug getting unique URLs with a warning' do
      warnings = logged { build(layouts(%w[autopage_tags]), 'tags' => { 'slugify' => { 'mode' => 'default' } }) }
      expect(urls).to include('/tag/c/index.html', '/tag/c-2/index.html', '/tag/machine-learning/index.html')
      expect(titles_at('/tag/c-2/index.html')).to eq(%w[Bravo])
      expect(warnings).to match(/autopages: tags.*C\+\+ and C# have the same slug `c`/)
    end
  end

  describe 'each kind on its own' do
    it "makes only the configured kind's pages when the other kinds have no layout, without warnings" do
      warnings = logged { build(layouts(%w[autopage_category]), 'categories' => { 'enabled' => true }) }
      expect(urls).to eq(['/category/news/index.html'])
      expect(warnings).not_to match(/PaginateProcessor/)
    end

    it 'turns a kind off with enabled: false' do
      build(layouts, 'tags' => { 'enabled' => false }, 'collections' => { 'enabled' => false })
      expect(urls).to eq(['/category/news/index.html'])
    end

    it 'warns about a configured kind without its layout, and makes none of its pages' do
      warnings = logged { build(layouts(%w[autopage_category]), 'tags' => { 'layouts' => ['tags.html'] }) }
      expect(urls).to eq(['/category/news/index.html'])
      expect(warnings).to include('_config.yml (autopages: tags): there is no layout tags.html; no tags pages are made')
    end
  end

  describe 'per kind' do
    it 'takes its layout (in a folder too), permalink, title and, from the layout, its sort and page size' do
      sorted = "---\npagination:\n  sort_field: title\n  sort_reverse: false\n  per_page: 1\n---\n#{AUTOPAGE_LAYOUT}"
      build({ '_layouts/kinds/tag.html' => sorted, '_layouts/category.html' => AUTOPAGE_LAYOUT },
            'tags' => { 'layouts' => ['kinds/tag.html'], 'permalink' => '/topics/:tag', 'title' => 'On :tag' },
            'categories' => { 'layouts' => ['category.html'], 'permalink' => '/c/:cat/', 'title' => 'In :cat' },
            'pagination' => { 'per_page' => 5 })
      expect(titles_at('/topics/ruby/index.html')).to eq(%w[Alpha])
      expect(page_at('/topics/ruby/index.html').data.values_at('layout', 'title')).to eq(['kinds/tag', 'On Ruby'])
      expect(page_at('/topics/ruby/page3/index.html').data['title']).to eq('On Ruby - page 3')
      expect(titles_at('/c/news/index.html')).to eq(%w[Bravo Alpha])
      expect(page_at('/c/news/index.html').data['title']).to eq('In News')
    end

    it "takes the title and permalink of the layout's autopages: front matter" do
      layout = "---\nautopages:\n  title: 'Tag :tag'\n  permalink: /t/:tag\n---\n#{AUTOPAGE_LAYOUT}"
      build({ '_layouts/autopage_tags.html' => layout }, 'tags' => { 'title' => 'ignored :tag' })
      expect(page_at('/t/ruby/index.html').data['title']).to eq('Tag Ruby')
    end
  end

  describe 'no empty pages' do
    it 'makes no page for a name only hidden items have' do
      build(layouts(%w[autopage_tags]), 'tags' => {})
      expect(urls.grep(/secret/)).to eq([])
    end
  end

  describe 'no duplicates' do
    it 'gives names that differ only in case or surrounding spaces one page, named as first written' do
      build(layouts(%w[autopage_tags]), 'tags' => {})
      expect(urls.grep(%r{/tag/ruby/})).to eq(['/tag/ruby/index.html'])
      expect(titles_at('/tag/ruby/index.html')).to eq(%w[Charlie Bravo Alpha])
      expect(@built.html('tag/ruby/index.html').at('h1').text).to eq('Ruby')
    end
  end

  describe 'collections' do
    it 'makes a page set per collection, posts included' do
      build(layouts(%w[autopage_collection]).merge('_docs/one.md' => "---\ntitle: One\n---\n"),
            { 'collections' => {} }, 'collections' => { 'docs' => { 'output' => true } })
      expect(urls).to include('/collection/posts/index.html', '/collection/docs/index.html')
      expect(titles_at('/collection/docs/index.html')).to eq(%w[One])
      expect(titles_at('/collection/posts/index.html')).to eq(%w[Charlie Bravo Alpha])
    end
  end

  describe 'with other plugins' do
    it 'are made before the generators of other plugins run' do
      seen = []
      generator = Class.new(Jekyll::Generator) do
        safe true
        define_method(:generate) { |site| seen.concat(site.pages.map(&:url)) }
      end
      build(layouts(%w[autopage_tags]), 'tags' => {})
      expect(seen).to include('/tag/ruby/index.html')
    ensure
      Jekyll::Generator.descendants.delete(generator)
    end

    it 'steps aside when jekyll-paginate-v2 is loaded' do
      stub_const('Jekyll::PaginateV2', Class.new)
      Jekyll::Spaceship::Paginate::Legacy.reset_warning
      warnings = logged { build(layouts(%w[autopage_tags]), 'tags' => {}) }
      expect(urls).to eq([])
      expect(warnings).to match(/jekyll-paginate-v2 is loaded/)
    end
  end

  describe 'config' do
    it 'warns about unknown options' do
      warnings = logged { build(layouts(%w[autopage_tags]), 'tag' => {}, 'tags' => { 'sort' => 'x' }) }
      expect(warnings).to include('_config.yml (autopages): unknown autopages option `tag` is ignored')
      expect(warnings).to include('_config.yml (autopages: tags): unknown autopages option `sort` is ignored')
    end

    it "warns about unknown options in the layout's pagination: front matter" do
      layout = "---\npagination:\n  sort_by: title\n---\n#{AUTOPAGE_LAYOUT}"
      warnings = logged { build({ '_layouts/autopage_tags.html' => layout }, 'tags' => {}) }
      expect(warnings).to include('_layouts/autopage_tags.html: unknown pagination option `sort_by` is ignored')
    end

    it 'is off without enabled: true, and with pagination: enabled: false' do
      build(layouts, { 'enabled' => false })
      expect(urls).to eq([])
      @built.cleanup
      build(layouts, {}, 'pagination' => { 'enabled' => false })
      expect(urls).to eq([])
    end

    it "makes no pages for a kind whose layout's front matter turns the processor off" do
      build({ '_layouts/autopage_tags.html' => "---\njekyll-spaceship: false\n---\n#{AUTOPAGE_LAYOUT}" }, 'tags' => {})
      expect(urls).to eq([])
    end

    it 'makes the same pages when the site is built again' do
      build(layouts(%w[autopage_tags]), 'tags' => {})
      before = urls
      @built.site.process
      expect(urls).to eq(before)
    end
  end
end
