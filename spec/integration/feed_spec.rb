# frozen_string_literal: true

require 'nokogiri'
require 'open3'

RSpec.describe 'feed (feed-processor)' do
  include SiteHelpers

  # config: the site config, with :processors (feed-processor alone by
  # default) and :options (of feed-processor)
  def build(files, config = {})
    config = config.dup
    spaceship = { 'processors' => config.delete(:processors) || ['feed-processor'] }
    options = config.delete(:options)
    spaceship['feed-processor'] = options if options
    config = { 'url' => 'https://example.com', 'title' => 'Site' }.merge(config).merge('jekyll-spaceship' => spaceship)
    @built = build_site(files, config: config)
  end

  after { @built&.cleanup }

  def self.page(front = {}, body = "Body.\n")
    "---\n#{front.map { |k, v| "#{k}: #{v}" }.join("\n")}\n---\n#{body}"
  end

  def self.post(date, slug, front = {})
    ["_posts/#{date}-#{slug}.md", page({ 'title' => slug.capitalize }.merge(front))]
  end

  def page(...)
    self.class.page(...)
  end

  def post(...)
    self.class.post(...)
  end

  # the feed, parsed strictly: a well-formed XML document
  def xml(path = 'feed.xml')
    doc = Nokogiri::XML(@built.output(path)) { |config| config.strict }
    doc.remove_namespaces!
    doc
  end

  def titles(path = 'feed.xml')
    xml(path).xpath('//entry/title').map(&:text)
  end

  def title(path = 'feed.xml')
    xml(path).at('/feed/title')&.text
  end

  def written?(path)
    File.exist?(File.join(@built.dir, '_site', path))
  end

  def feeds
    Dir.glob('**/*.xml', base: File.join(@built.dir, '_site')).sort
  end

  describe 'with jekyll-feed loaded' do
    before { stub_const('JekyllFeed', Module.new) }

    it 'writes nothing and says once per build how to switch' do
      log = logged(:info) do
        build('index.md' => page, '_posts/2024-01-01-a.md' => page)
        @built.site.process
      end
      expect(written?('feed.xml')).to be(false)
      expect(log.scan('jekyll-feed is loaded').size).to eq(2)
      expect(log).to include('remove jekyll-feed from your Gemfile')
    end
  end

  it 'steps aside for the real jekyll-feed, which writes the feed and its {% feed_meta %} alone' do
    script = <<~RUBY
      require 'jekyll'
      require 'jekyll-feed'
      require 'jekyll-spaceship'
      require 'tmpdir'
      Dir.mktmpdir do |dir|
        File.write(File.join(dir, 'index.html'), "---\\n---\\n{% feed_meta %}")
        Dir.mkdir(File.join(dir, '_posts'))
        File.write(File.join(dir, '_posts', '2024-01-01-a.md'), "---\\ntitle: A\\n---\\nHi\\n")
        site = Jekyll::Site.new(Jekyll.configuration('source' => dir, 'destination' => File.join(dir, '_site'),
          'url' => 'https://example.com', 'title' => 'My "site"', 'quiet' => true,
          'jekyll-spaceship' => { 'processors' => ['feed-processor'] }))
        site.process
        puts site.pages.select { |p| p.url == '/feed.xml' }.map(&:class).inspect
        puts File.read(File.join(dir, '_site', 'index.html'))
      end
    RUBY
    out, err, status = Open3.capture3('ruby', '-e', script)
    expect(status).to be_success, err
    lines = out.lines.map(&:chomp)
    expect(lines[0]).to eq('[JekyllFeed::PageWithoutAFile]')
    # the same <link> spaceship writes
    build({ 'index.html' => "---\n---\n{% feed_meta %}" }, 'title' => 'My "site"')
    expect(@built.output('index.html')).to eq(lines[1])
  end

  describe '{% feed_meta %}' do
    it 'writes the <link> to the feed, at feed.path' do
      build({ 'index.html' => "---\n---\n{% feed_meta %}" }, 'feed' => { 'path' => '/blog/feed.atom' })
      expect(@built.output('index.html'))
        .to eq('<link type="application/atom+xml" rel="alternate" href="https://example.com/blog/feed.atom" title="Site" />')
    end

    it 'links a chosen feed, titled as it is' do
      build({ 'index.html' => "---\nfeed: /feed/tags/ruby.xml\n---\n{% feed_meta page.feed %}|{% feed_meta /feed.xml %}",
              '_posts/2024-01-01-a.md' => page('tags' => '[ruby]') }, options: { 'groups' => 'tags' })
      expect(@built.output('index.html')).to eq(
        '<link type="application/atom+xml" rel="alternate" href="https://example.com/feed/tags/ruby.xml" ' \
        'title="Site | ruby" />|<link type="application/atom+xml" rel="alternate" ' \
        'href="https://example.com/feed.xml" title="Site" />'
      )
    end

    it "links the posts' feed at its collection path" do
      build({ 'index.html' => "---\n---\n{% feed_meta %}" }, 'feed' => { 'collections' => { 'posts' => { 'path' => '/atom.xml' } } })
      expect(@built.output('index.html')).to include('href="https://example.com/atom.xml"')
      expect(written?('atom.xml')).to be(true)
    end

    it 'writes nothing without feed-processor in the processors list' do
      build({ 'index.html' => "---\n---\n[{% feed_meta %}]" }, processors: ['table-processor'])
      expect(@built.output('index.html')).to eq('[]')
      expect(written?('feed.xml')).to be(false)
    end

    it 'says once per build why {% feed_meta %} writes nothing without feed-processor' do
      warnings = []
      allow(Jekyll.logger).to receive(:warn).and_wrap_original do |original, topic, message = nil|
        warnings << message.to_s
        original.call(topic, message)
      end
      build({ 'index.html' => "---\n---\n{% feed_meta %}", 'b.html' => "---\n---\n{% feed_meta %}" },
            processors: ['table-processor'])
      expect(warnings.grep(/\{% feed_meta %\} writes nothing/).size).to eq(1)
      expect(warnings.grep(/\{% feed_meta %\}/).first).to include('feed-processor')
    end
  end

  describe 'the feed' do
    it 'is updated when its newest entry is, not at every build' do
      build([post('2024-01-01', 'a', 'last_modified_at' => "'2024-05-01 00:00:00 +00:00'"),
             post('2024-02-01', 'b')].to_h)
      expect(Time.iso8601(xml.at('/feed/updated').text)).to eq(Time.utc(2024, 5, 1))
    end

    it 'without entries, is updated at the build time' do
      build({ 'index.md' => page }, 'time' => '2024-06-01 12:00:00 +0000')
      expect(Time.iso8601(xml.at('/feed/updated').text)).to eq(Time.utc(2024, 6, 1, 12))
    end

    it 'never replaces a file the site has at its path: a page with that permalink' do
      build('index.md' => page, 'atom.xml' => page({ 'permalink' => '/feed.xml', 'layout' => 'null' }, '<feed>own</feed>'),
            '_posts/2024-01-01-a.md' => page)
      expect(@built.output('feed.xml')).to eq('<feed>own</feed>')
      expect(@built.site.pages.count { |p| p.url == '/feed.xml' }).to eq(1)
    end

    it 'escapes URLs and titles, and stays well-formed' do
      build('_posts/2024-01-01-q.md' => page('title' => "'<b>Q&A</b> \"x\"'", 'permalink' => '/q&a/<x>/'))
      # type="html": the title is HTML, as jekyll-feed writes it
      expect(titles).to eq(['Q&amp;A “x”'])
      expect(xml.at('//entry/link')['href']).to eq('https://example.com/q&a/%3Cx%3E/')
    end

    it 'gives an author map without a name an empty name, not the map' do
      build({ '_posts/2024-01-01-a.md' => page('author' => '{ twitter: ann }') }, 'author' => { 'twitter' => 'site' })
      expect(xml.xpath('//author/name').map(&:text)).to eq(['', ''])
    end
  end

  describe "Jekyll's publish rules" do
    files = [
      post('2024-01-01', 'now'),
      post('2024-01-02', 'flagged', 'draft' => 'true'),
      post('2024-01-03', 'hidden', 'published' => 'false'),
      post('2024-01-04', 'unlisted', 'feed' => 'false'),
      post('2099-01-01', 'later'),
      ['_drafts/draft.md', page('title' => 'Draft')]
    ].to_h

    it 'leaves out drafts, future and unpublished posts, and `feed: false`' do
      build(files)
      expect(titles).to eq(['Now'])
    end

    it 'lists them when Jekyll publishes them (future, unpublished, show_drafts)' do
      build(files, 'future' => true, 'unpublished' => true, 'show_drafts' => true)
      expect(titles).to contain_exactly('Later', 'Draft', 'Hidden', 'Flagged', 'Now')
    end
  end

  describe 'jekyll-feed config' do
    it 'writes collection, category and tag feeds at their paths, with posts_limit' do
      files = (1..3).to_h { |n| post("2024-01-0#{n}", "p#{n}", 'tags' => '[ruby, "two words"]', 'categories' => '[news]') }
      files['_docs/d.md'] = page('title' => 'D', 'date' => '2024-01-05')
      build(files, 'collections' => { 'docs' => { 'output' => true } },
                   'feed' => { 'posts_limit' => 2, 'categories' => ['news'], 'tags' => true,
                               'collections' => { 'docs' => { 'path' => '/docs.atom' } } })
      expect(feeds).to eq(%w[feed.xml feed/by_tag/ruby.xml feed/news.xml])
      expect(written?('docs.atom')).to be(true)
      expect(titles).to eq(%w[P3 P2])
      expect([title('feed/news.xml'), title('feed/by_tag/ruby.xml'), title('docs.atom')])
        .to eq(['Site | News', 'Site | ruby', 'Site | Docs'])
    end

    it 'says which tags have no tag feed, as jekyll-feed writes none for them' do
      log = logged(:info) { build({ '_posts/2024-01-01-a.md' => page('tags' => '[c#, ok]') }, 'feed' => { 'tags' => true }) }
      expect(log).to include('tags: no feed for "c#"', '`groups: tags`')
      expect(feeds).to eq(%w[feed.xml feed/by_tag/ok.xml])
    end

    it 'writes nothing in development with disable_in_development' do
      allow(Jekyll).to receive(:env).and_return('development')
      build({ '_posts/2024-01-01-a.md' => page }, 'feed' => { 'disable_in_development' => true })
      expect(written?('feed.xml')).to be(false)
    end

    it 'excerpt_only leaves content out, and a post can set it either way' do
      build({ '_posts/2024-01-01-a.md' => page('feed' => '{ excerpt_only: false }'),
              '_posts/2024-01-02-b.md' => page }, 'feed' => { 'excerpt_only' => true })
      expect(xml.xpath('//entry').map { |e| e.at('content') ? 'content' : 'none' }).to eq(%w[none content])
    end
  end

  describe 'group feeds (groups:)' do
    tagged = [
      post('2024-01-01', 'a', 'tags' => '["Machine Learning", Go, "C#"]'),
      post('2024-01-02', 'b', 'tags' => '[machine learning, go, C, café, data-science]'),
      post('2024-01-03', 'c', 'tags' => '[Go]')
    ].to_h

    it 'writes a feed per tag, titled with it, at the slug pagination gives it' do
      log = logged { build(tagged, options: { 'groups' => 'tags' }) }
      expect(feeds).to eq(%w[feed.xml feed/tags/c-2.xml feed/tags/c.xml feed/tags/café.xml feed/tags/data-science.xml
                             feed/tags/go.xml feed/tags/machine-learning.xml])
      expect(title('feed/tags/machine-learning.xml')).to eq('Site | Machine Learning')
      expect(titles('feed/tags/go.xml')).to eq(%w[C B A])
      expect(titles('feed/tags/c.xml')).to eq(%w[A])
      expect(titles('feed/tags/c-2.xml')).to eq(%w[B])
      expect(log).to include('C# and C have the same slug `c`')
      expect(xml('feed/tags/café.xml').at('/feed/id').text).to eq('https://example.com/feed/tags/caf%C3%A9.xml')
    end

    it 'groups on any field, with pagination options and a path' do
      build([post('2024-01-01', 'a', 'author' => 'Ann Lee'), post('2024-01-02', 'b', 'author' => 'Bob'),
             post('2024-01-03', 'c', 'categories' => '[news]')].to_h,
            options: { 'groups' => { 'on' => 'author', 'path' => '/by/:group.atom', 'where' => { 'none' => ['Bob'] } } })
      expect(feeds).to eq(%w[feed.xml])
      expect(Dir.glob('by/*', base: File.join(@built.dir, '_site'))).to eq(['by/ann-lee.atom'])
      expect(title('by/ann-lee.atom')).to eq('Site | Ann Lee')
    end

    it 'keeps jekyll-feed tag feeds as they are' do
      build(tagged, 'feed' => { 'tags' => true }, options: { 'groups' => 'categories' })
      # on a case-insensitive file system, Go.xml and go.xml are one file
      expect(@built.site.pages.map(&:url).grep(/by_tag/).sort).to eq(%w[/feed/by_tag/C.xml /feed/by_tag/Go.xml /feed/by_tag/go.xml])
    end
  end

  describe 'more feeds (feeds:)' do
    files = [
      post('2024-01-01', 'a', 'lang' => 'en', 'tags' => '[x]'),
      post('2024-01-03', 'b', 'lang' => 'fr'),
      ['_notes/n.md', page('title' => 'N', 'date' => '2024-01-02', 'lang' => 'en')],
      ['_notes/m.md', page('title' => 'M', 'date' => '2024-01-04', 'lang' => 'en', 'tags' => '[x]')]
    ].to_h
    collections = { 'collections' => { 'notes' => { 'output' => true } } }

    it 'lists several collections, with where, sort and limit' do
      build(files, collections.merge(options: { 'feeds' => [
                                       { 'path' => '/en.xml', 'title' => 'English', 'collections' => %w[posts notes],
                                         'where' => { 'lang' => 'en' }, 'limit' => 5 },
                                       { 'path' => 'by-title.xml', 'collections' => %w[posts notes], 'sort' => 'title', 'limit' => 3 }
                                     ] }))
      expect(title('en.xml')).to eq('English')
      expect(titles('en.xml')).to eq(%w[M N A])
      expect(titles('by-title.xml')).to eq(%w[A B M])
    end

    it 'replaces /feed.xml, and has its own group feeds' do
      build(files, collections.merge(options: { 'feeds' => [
                                       { 'path' => '/feed.xml', 'collections' => %w[posts notes], 'groups' => 'tags' }
                                     ] }))
      expect(titles).to eq(%w[M B N A])
      expect(titles('feed/x.xml')).to eq(%w[M A])
      expect(title('feed/x.xml')).to eq('Site | x')
    end
  end

  describe 'archived feeds (paged:)' do
    it 'writes full archives of the oldest entries, linked as RFC 5005 says' do
      build((1..7).to_h { |n| post("2024-01-0#{n}", "p#{n}") }, 'feed' => { 'posts_limit' => 2 }, options: { 'paged' => 3 })
      expect(titles).to eq(%w[P7 P6])
      links = ->(path) { xml(path).xpath('/feed/link').to_h { |l| [l['rel'], l['href'].delete_prefix('https://example.com')] } }
      expect(links.call('feed.xml')).to include('prev-archive' => '/feed/archive/2.xml')
      expect(titles('feed/archive/1.xml')).to eq(%w[P3 P2 P1])
      expect(titles('feed/archive/2.xml')).to eq(%w[P6 P5 P4])
      expect(links.call('feed/archive/1.xml')).to include('current' => '/feed.xml', 'next-archive' => '/feed/archive/2.xml')
      expect(links.call('feed/archive/2.xml')).to include('current' => '/feed.xml', 'prev-archive' => '/feed/archive/1.xml')
      expect(links.call('feed/archive/1.xml')).not_to include('prev-archive')
      archive = Nokogiri::XML(@built.output('feed/archive/1.xml'))
      expect(archive.at_xpath('//fh:archive', 'fh' => 'http://purl.org/syndication/history/1.0')).not_to be_nil
      expect(feeds).to eq(%w[feed.xml feed/archive/1.xml feed/archive/2.xml])
    end

    it 'archives in date order whatever the sort, and warns of archives at a taken path' do
      log = logged do
        build((1..4).to_h { |n| post("2024-01-0#{n}", "p#{5 - n}") },
              options: { 'paged' => 2, 'feeds' => [{ 'path' => '/feed.atom', 'sort' => 'title' }] })
      end
      expect(titles('feed/archive/1.xml')).to eq(%w[P3 P4])
      expect(log).to include('paged: /feed/archive/1.xml is taken, so /feed.atom has 0 archives')
      expect(xml('feed.atom').xpath('/feed/link').map { |l| l['rel'] }).not_to include('prev-archive')
    end

    it 'lists in the feed every entry no archive has' do
      build((1..5).to_h { |n| post("2024-01-0#{n}", "p#{n}") }, 'feed' => { 'posts_limit' => 1 }, options: { 'paged' => 3 })
      expect(titles).to eq(%w[P5 P4])
    end
  end

  describe 'unusual values' do
    it 'writes tag feeds of numeric tags' do
      build({ '_posts/2024-01-01-a.md' => page('tags' => '[2024, ruby]') }, 'feed' => { 'tags' => { 'only' => [2024] } })
      expect(titles('feed/by_tag/2024.xml')).to eq(['A'])
    end

    it "writes the site's author as jekyll-feed, and no empty email for an entry" do
      build({ '_posts/2024-01-01-a.md' => page('author' => 'carl'),
              '_data/authors.yml' => "ann: { name: Ann Author }\ncarl: { name: Carl, email: '' }\n" }, 'author' => 'ann')
      expect(xml.at('/feed/author').to_xml.gsub(/\s/, '')).to eq('<author><name>ann</name></author>')
      expect(xml.at('//entry/author').to_xml.gsub(/\s/, '')).to eq('<author><name>Carl</name></author>')
    end
  end

  describe 'config' do
    it 'warns once per build of unknown options and bad values, naming _config.yml' do
      log = logged do
        build({ 'index.md' => page }, 'feed' => { 'posts_limits' => 3, 'posts_limit' => -1 },
                                      options: { 'safe' => 'yes', 'paged' => 'x', 'group' => 'tags',
                                                 'feeds' => [{ 'title' => 'x' }, { 'path' => '/a.xml', 'limt' => 1 }] })
      end
      expect(log).to include('_config.yml (feed): unknown option `posts_limits` is ignored')
      expect(log).to include('_config.yml (feed): posts_limit must be a number of 0 or more, not -1; 10 is used')
      source = '_config.yml (jekyll-spaceship: feed-processor)'
      expect(log).to include("#{source}: unknown option `group` is ignored", "#{source}: safe must be true or false",
                             "#{source}: paged must be true, false or a number", "#{source}: feeds[0] needs a path",
                             "#{source}: feeds[1]: unknown option `limt` is ignored")
      expect(log.scan('unknown option `posts_limits`').size).to eq(1)
    end

    it 'warns of feeds written to one path, and keeps the first' do
      log = logged do
        build({ '_posts/2024-01-01-a.md' => page('tags' => '[a]') },
              'feed' => { 'collections' => 'posts' },
              options: { 'groups' => { 'on' => 'tags', 'path' => '/x/:group.xml' },
                         'feeds' => [{ 'path' => '/x/a.xml', 'title' => 'Other' }] })
      end
      expect(log).to include('collections must be a list or a map of collections, not "posts"')
      expect(log).to include('two feeds are written to /x/a.xml; the first is kept')
      expect(title('x/a.xml')).to eq('Site | a')
    end

    it 'warns of a bad group, and of a group path without :group' do
      log = logged { build({ 'index.md' => page }, options: { 'groups' => { 'by' => 'week' } }) }
      expect(log).to include('groups: group needs a field name in on:')
      log = logged do
        build({ '_posts/2024-01-01-a.md' => page('tags' => '[a]') }, options: { 'groups' => { 'on' => 'tags', 'path' => '/t.xml' } })
      end
      expect(log).to include('groups: path must have :group in it, not "/t.xml"; the default is used')
      expect(written?('feed/tags/a.xml')).to be(true)
    end
  end

  describe 'rebuilds' do
    it 'writes the same feeds when the site is processed again, from the cache' do
      build('_posts/2024-01-01-a.md' => page({}, "<script>x</script>\n\nBody.\n"), 'index.md' => page)
      first = @built.output('feed.xml')
      expect(Jekyll::Spaceship::Cache.keys.size).to be_positive
      @built.site.process
      expect(@built.output('feed.xml')).to eq(first)
      expect(@built.site.pages.count { |p| p.url == '/feed.xml' }).to eq(1)
    end

    it 'renders, for its content, a post an incremental build skips' do
      build({ '_posts/2024-01-01-a.md' => page({}, "**Body**\n") }, 'incremental' => true)
      @built.site.process
      expect(xml.at('//entry/content').text).to include('<strong>Body</strong>')
    end
  end

  describe 'a few thousand posts' do
    # Measured: 2,000 posts in 20 tag feeds and 80 archives take about
    # 0.2 s in the generator and the writer: each entry is read and made
    # safe once, however many feeds list it, and only titles smartify can
    # change go through Kramdown.
    it 'writes their feeds and archives in one pass over them' do
      files = (1..2000).to_h do |n|
        post("20#{10 + (n % 10)}-0#{1 + (n % 9)}-#{10 + (n % 18)}", "p#{n}", 'tags' => "[t#{n % 20}]")
      end
      build(files, options: { 'groups' => 'tags', 'paged' => 50 })
      site = @built.site
      site.pages.reject! { |p| p.is_a?(Jekyll::PageWithoutAFile) }
      started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      Jekyll::Spaceship::Feed::Generator.new.generate(site)
      Jekyll::Spaceship::Feed::Writer.finish(site)
      elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - started
      pages = site.pages.select { |p| p.is_a?(Jekyll::PageWithoutAFile) }
      # 21 feeds, 40 archives of the main feed and 2 of each tag feed
      expect(pages.size).to eq(21 + 40 + 40)
      expect(pages.map(&:output)).to all(include('</feed>'))
      expect(elapsed).to be < 5
    end
  end
end
