# frozen_string_literal: true

# Search-friendly metadata of paginated pages: later pages get their own
# description, each page is its own canonical, and optionally the tags in
# <head> (canonical, description, prev / next), never twice.
RSpec.describe 'the page metadata of paginated pages' do
  include SiteHelpers

  def layout(head = '')
    title = head.include?('{% seo') ? '' : '<title>{{ page.title }}</title>'
    <<~HTML
      <!DOCTYPE html>
      <html><head><meta charset="utf-8">#{title}#{head}</head>
      <body><p class="description">{{ page.description }}</p></body></html>
    HTML
  end

  def posts(count)
    (1..count).to_h { |n| [format('_posts/2024-01-%02d-post-%d.md', n, n), "---\ntitle: Post #{n}\n---\nText.\n"] }
  end

  def index(front = "description: Notes on Ruby\n", paginate = '')
    "---\nlayout: list\ntitle: Blog\n#{front}paginate:\n  per_page: 1\n#{paginate}---\n"
  end

  def build(index: self.index, head: '', config: {}, files: {})
    @built = build_site(posts(3).merge('_layouts/list.html' => layout(head), 'index.md' => index).merge(files),
                        config: { 'permalink' => 'pretty' }.merge(config))
  end

  def seo(options)
    { 'jekyll-spaceship' => { 'paginate-processor' => { 'seo' => options } } }
  end

  def page_at(url)
    @built.site.pages.find { |page| page.url == url }
  end

  def head(path)
    @built.html(path).at('head')
  end

  after { @built&.cleanup }

  describe 'descriptions' do
    it 'gives later pages their own description, and leaves page 1 as it is' do
      build
      expect(page_at('/').data['description']).to eq('Notes on Ruby')
      expect(page_at('/page/2/').data['description']).to eq('Notes on Ruby (page 2 of 3)')
      expect(@built.html('page/3/index.html').at('.description').text).to eq('Notes on Ruby (page 3 of 3)')
    end

    it 'never invents one' do
      build(index: index(''))
      expect(page_at('/page/2/').data).not_to have_key('description')
    end

    it 'takes a pattern, with :title, or false, from the page or the site defaults' do
      build(index: index("description: Notes\n", "  description: ':title, :num/:max: :description'\n"))
      expect(page_at('/page/2/').data['description']).to eq('Blog - page 2, 2/3: Notes')
      @built.cleanup
      build(config: { 'jekyll-spaceship' => { 'paginate-processor' => { 'defaults' => { 'description' => false } } } })
      expect(page_at('/page/2/').data['description']).to eq('Notes on Ruby')
    end

    it 'names a bad pattern and uses the default' do
      warnings = logged { build(index: index("description: Notes\n", "  description: 3\n")) }
      expect(warnings).to include('description must be text or false')
      expect(page_at('/page/2/').data['description']).to eq('Notes (page 2 of 3)')
    end

    it "numbers stable pages as their titles do, by the number in their URL" do
      build(index: index("description: Notes\n", "  stable: true\n  title: ':num/:max'\n  description: ':num/:max'\n"))
      %w[/page/2/ /page/1/].each do |url|
        expect(page_at(url).data['description']).to eq(page_at(url).data['title'])
      end
      expect(page_at('/page/1/').data['title']).to start_with('1/')
    end

    it 'describes the later pages of groups too' do
      tagged = "---\nlayout: list\ntitle: Tags\ndescription: By tag\npaginate:\n  per_page: 1\n  group: tags\n---\n"
      @built = build_site(posts(3).transform_values { |text| text.sub('title:', "tags: [ruby]\ntitle:") }
                                  .merge('_layouts/list.html' => layout, 'tags.md' => tagged),
                          config: { 'permalink' => 'pretty' })
      expect(page_at('/tags/ruby/page/2/').data['description']).to eq('ruby - By tag (page 2 of 3)')
    end

    it 'gives every page of every group its own description' do
      tagged = "---\nlayout: list\ntitle: Tags\ndescription: By tag\npaginate:\n  per_page: 1\n  group: tags\n---\n"
      files = posts(4).each_with_index.to_h do |(path, text), index|
        [path, text.sub('title:', "tags: [ruby#{index.even? ? ', go' : ''}]\ntitle:")]
      end
      @built = build_site(files.merge('_layouts/list.html' => layout, 'tags.md' => tagged), config: { 'permalink' => 'pretty' })
      pages = @built.site.pages.select { |page| page.url.start_with?('/tags/') && page.data['paginated'] }
      expect(pages.map(&:url)).to include('/tags/ruby/page/2/', '/tags/go/page/2/')
      descriptions = pages.map { |page| page.data['description'] }
      expect(descriptions.uniq.size).to eq(pages.size), descriptions.inspect
      expect(page_at('/tags/go/page/2/').data['description']).to eq('go - By tag (page 2 of 2)')
    end

    describe 'of the first pages of groups' do
      def build_tags(paginate = '', front = "description: By tag\n", config = {})
        tagged = "---\nlayout: list\ntitle: Tags\n#{front}paginate:\n  per_page: 1\n  group: tags\n#{paginate}---\n"
        @built = build_site(posts(3).transform_values { |text| text.sub('title:', "tags: [ruby]\ntitle:") }
                                    .merge('_layouts/list.html' => layout(config.delete(:head).to_s), 'tags.md' => tagged),
                            config: { 'permalink' => 'pretty' }.merge(config))
      end

      it 'names the group, and leaves the declaring page as it is' do
        build_tags
        expect(page_at('/tags/').data['description']).to eq('By tag')
        expect(page_at('/tags/ruby/').data['description']).to eq('ruby - By tag')
        expect(page_at('/tags/ruby/page/2/').data['description']).to eq('ruby - By tag (page 2 of 3)')
      end

      it 'takes a group_description pattern, or false to keep the description of the page' do
        build_tags("  group_description: ':title: :name1 (:description)'\n")
        expect(page_at('/tags/ruby/').data['description']).to eq('ruby - Tags: ruby (By tag)')
        @built.cleanup
        build_tags("  group_description: false\n")
        expect(page_at('/tags/ruby/').data['description']).to eq('By tag')
        # later pages build on it: the page's description, numbered
        expect(page_at('/tags/ruby/page/2/').data['description']).to eq('By tag (page 2 of 3)')
      end

      it 'never invents one' do
        build_tags('', '')
        expect(page_at('/tags/ruby/').data).not_to have_key('description')
      end

      it 'drops a canonical_url copied from the declaring page' do
        build_tags('', "description: By tag\ncanonical_url: https://example.com/tags/\n")
        expect(page_at('/tags/').data['canonical_url']).to eq('https://example.com/tags/')
        expect(page_at('/tags/ruby/').data).not_to have_key('canonical_url')
      end

      it 'gets its own canonical and description tags with head: true' do
        build_tags('', "description: By tag\ncanonical_url: https://example.com/tags/\n",
                   seo('head' => true).merge('url' => 'https://example.com'))
        head = head('tags/ruby/index.html')
        expect(head.css('link[rel="canonical"]').map { |link| link['href'] }).to eq(['https://example.com/tags/ruby/'])
        expect(head.css('meta[name="description"]').map { |meta| meta['content'] }).to eq(['ruby - By tag'])
      end

      it 'gets its own canonical and description from jekyll-seo-tag' do
        build_tags('', "description: By tag\ncanonical_url: https://example.com/tags/\n",
                   { head: '{% seo %}', 'plugins' => ['jekyll-seo-tag'], 'url' => 'https://example.com', 'title' => 'Site' })
        head = head('tags/ruby/index.html')
        expect(head.css('link[rel="canonical"]').map { |link| link['href'] }).to eq(['https://example.com/tags/ruby/'])
        expect(head.css('meta[name="description"]').map { |meta| meta['content'] }).to eq(['ruby - By tag'])
      end
    end

    it "keeps jekyll-paginate's descriptions as that plugin makes them, and adds the tags" do
      @built = build_site(posts(3).merge('_layouts/list.html' => layout, 'index.html' => "---\nlayout: list\ndescription: D\n---\n"),
                          config: { 'paginate' => 1 }.merge(seo('head' => true, 'rel_links' => true)))
      expect(page_at('/page2/').data['description']).to eq('D')
      expect(head('page2/index.html').css('link').map { |link| [link['rel'], link['href']] })
        .to eq([%w[canonical /page2/], %w[prev /], %w[next /page3]]) # jekyll-paginate's links
    end
  end

  describe 'canonical URLs' do
    it 'drops a canonical_url copied from page 1, so each page is its own' do
      build(index: index("canonical_url: https://example.com/\n"))
      expect(page_at('/').data['canonical_url']).to eq('https://example.com/')
      expect(page_at('/page/2/').data).not_to have_key('canonical_url')
    end
  end

  describe 'tags in <head>' do
    it 'adds none by default' do
      build
      expect(head('page/2/index.html').css('link[rel], meta[name="description"]')).to be_empty
    end

    it 'adds the canonical and description with head: true, with absolute URLs when the site has a url' do
      build(config: seo('head' => true).merge('url' => 'https://example.com', 'baseurl' => '/blog'))
      head = head('page/2/index.html')
      expect(head.css('link[rel="canonical"]').map { |link| link['href'] }).to eq(['https://example.com/blog/page/2/'])
      expect(head.css('meta[name="description"]').map { |meta| meta['content'] }).to eq(['Notes on Ruby (page 2 of 3)'])
      expect(head('index.html').at('link[rel="canonical"]')['href']).to eq('https://example.com/blog/')
    end

    it 'gives root-relative URLs without a site url, and no description where the page has none' do
      build(index: index(''), config: seo('head' => true))
      expect(head('page/2/index.html').at('link[rel="canonical"]')['href']).to eq('/page/2/')
      expect(head('page/2/index.html').at('meta[name="description"]')).to be_nil
    end

    it 'adds prev and next links with rel_links: true' do
      build(config: seo('rel_links' => true).merge('url' => 'https://example.com'))
      links = ->(path) { head(path).css('link[rel="prev"], link[rel="next"]').map { |l| [l['rel'], l['href']] } }
      expect(links.call('index.html')).to eq([%w[next https://example.com/page/2/]])
      expect(links.call('page/2/index.html')).to eq([%w[prev https://example.com/], %w[next https://example.com/page/3/]])
      expect(links.call('page/3/index.html')).to eq([%w[prev https://example.com/page/2/]])
      expect(head('page/2/index.html').at('link[rel="canonical"]')).to be_nil
    end

    it 'never adds a tag the page already has' do
      existing = '<link rel="canonical" href="/mine/"><meta name="description" content="Mine">' \
                 '<link rel="prev" href="/p/"><link rel="next" href="/n/">'
      build(head: existing, config: seo('head' => true, 'rel_links' => true))
      head = head('page/2/index.html')
      expect(head.css('link[rel="canonical"]').map { |link| link['href'] }).to eq(['/mine/'])
      expect(head.css('meta[name="description"]').map { |meta| meta['content'] }).to eq(['Mine'])
      expect(head.css('link[rel="prev"]').size).to eq(1)
      expect(head.css('link[rel="next"]').size).to eq(1)
    end

    it 'follows changes of the description, with the build cache on' do
      allow(Jekyll::Cache).to receive(:clear_if_config_changed) if defined?(Jekyll::Cache)
      plain = "<!DOCTYPE html>\n<html><head><title>{{ page.title }}</title></head><body></body></html>\n"
      build(config: seo('head' => true, 'rel_links' => true), files: { '_layouts/list.html' => plain })
      expect(head('page/2/index.html').at('meta[name="description"]')['content']).to eq('Notes on Ruby (page 2 of 3)')
      File.write(File.join(@built.dir, 'index.md'), index("description: Notes on Python\n"))
      @built.site.process
      expect(head('index.html').at('meta[name="description"]')['content']).to eq('Notes on Python')
      expect(head('page/2/index.html').at('meta[name="description"]')['content']).to eq('Notes on Python (page 2 of 3)')
    end

    it 'follows changes of the number of pages, with the build cache on' do
      allow(Jekyll::Cache).to receive(:clear_if_config_changed) if defined?(Jekyll::Cache)
      plain = "<!DOCTYPE html>\n<html><head><title>{{ page.title }}</title></head><body></body></html>\n"
      build(index: index(''), config: seo('rel_links' => true), files: { '_layouts/list.html' => plain })
      expect(head('page/3/index.html').at('link[rel="next"]')).to be_nil
      # an older post: a new last page, the items of the others as they were
      File.write(File.join(@built.dir, '_posts/2023-12-31-post-0.md'), "---\ntitle: Post 0\n---\nText.\n")
      @built.site.process
      expect(head('page/3/index.html').at('link[rel="next"]')['href']).to eq('/page/4/')
    end

    it 'leaves pages that are not paginated alone' do
      build(files: { 'about.md' => "---\nlayout: list\ndescription: About\n---\n" },
            config: seo('head' => true, 'rel_links' => true))
      expect(head('about/index.html').css('link, meta[name="description"]')).to be_empty
    end
  end

  describe 'with jekyll-seo-tag' do
    def build_seo(options = {}, config = {})
      build(head: '{% seo %}',
            config: seo(options).merge('plugins' => ['jekyll-seo-tag'], 'url' => 'https://example.com', 'title' => 'Site')
                                .merge(config))
    end

    it 'gives each page its own title, description, canonical and prev / next' do
      build_seo
      head = head('page/2/index.html')
      # jekyll-seo-tag adds its own page number to the title
      expect(head.at('title').text).to eq('Page 2 of 3 for Blog - page 2 | Site')
      expect(head.css('meta[name="description"]').map { |meta| meta['content'] }).to eq(['Notes on Ruby (page 2 of 3)'])
      expect(head.css('link[rel="canonical"]').map { |link| link['href'] }).to eq(['https://example.com/page/2/'])
      expect(head.css('link[rel="prev"]').map { |link| link['href'] }).to eq(['https://example.com/'])
      expect(head.css('link[rel="next"]').map { |link| link['href'] }).to eq(['https://example.com/page/3/'])
    end

    it 'numbers the title once with an empty seo_paginator_message' do
      build_seo({}, 'seo_paginator_message' => '')
      expect(head('page/2/index.html').at('title').text).to eq('Blog - page 2 | Site')
    end

    it 'adds nothing twice with head: true and rel_links: true' do
      build_seo('head' => true, 'rel_links' => true)
      head = head('page/2/index.html')
      %w[link[rel="canonical"] meta[name="description"] link[rel="prev"] link[rel="next"]].each do |tag|
        expect(head.css(tag).size).to eq(1), tag
      end
    end
  end
end
