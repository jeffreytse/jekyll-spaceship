# frozen_string_literal: true

require 'nokogiri'
require 'open3'

RSpec.describe 'sitemap (sitemap-processor)' do
  include SiteHelpers

  # config: the site config, with :processors (sitemap-processor alone by
  # default), :options (of sitemap-processor) and :spaceship (more
  # jekyll-spaceship config)
  def build(files, config = {})
    config = config.dup
    spaceship = { 'processors' => config.delete(:processors) || ['sitemap-processor'] }.merge(config.delete(:spaceship) || {})
    options = config.delete(:options)
    spaceship['sitemap-processor'] = options if options
    config = { 'url' => 'https://example.com' }.merge(config).merge('jekyll-spaceship' => spaceship)
    @built = build_site(files, config: config)
  end

  after { @built&.cleanup }

  def page(front = {}, body = "Body.\n")
    "---\n#{front.map { |k, v| "#{k}: #{v}" }.join("\n")}\n---\n#{body}"
  end

  # the sitemap, parsed strictly: a well-formed XML document
  def xml(path = 'sitemap.xml')
    doc = Nokogiri::XML(@built.output(path)) { |config| config.strict }
    doc.remove_namespaces!
    doc
  end

  def locs(path = 'sitemap.xml')
    xml(path).xpath('//url/loc').map(&:text)
  end

  def lastmods
    xml.xpath('//url').to_h { |url| [url.at('loc').text, url.at('lastmod')&.text] }
  end

  def written?(path)
    File.exist?(File.join(@built.dir, '_site', path))
  end

  describe 'with jekyll-sitemap loaded' do
    before { stub_const('Jekyll::JekyllSitemap', Class.new) }

    it 'writes nothing and says once how to switch' do
      log = logged(:info) do
        build('index.md' => page('title' => 'Home'))
        @built.site.process
      end
      expect([written?('sitemap.xml'), written?('robots.txt')]).to eq([false, false])
      expect(log.scan('jekyll-sitemap is loaded').size).to eq(2) # once per build
      expect(log).to include('remove jekyll-sitemap from your Gemfile')
    end
  end

  it 'steps aside for the real jekyll-sitemap, which writes the files alone' do
    script = <<~RUBY
      require 'jekyll'
      require 'jekyll-sitemap'
      require 'jekyll-spaceship'
      require 'tmpdir'
      Dir.mktmpdir do |dir|
        File.write(File.join(dir, 'index.md'), "---\\ntitle: Home\\n---\\nHi\\n")
        site = Jekyll::Site.new(Jekyll.configuration('source' => dir, 'destination' => File.join(dir, '_site'),
          'url' => 'https://example.com', 'quiet' => true,
          'jekyll-spaceship' => { 'processors' => ['sitemap-processor'] }))
        site.process
        puts site.pages.count { |p| p.url == '/sitemap.xml' }
        puts File.read(File.join(dir, '_site', 'robots.txt'))
      end
    RUBY
    out, err, status = Open3.capture3('ruby', '-e', script)
    expect(status).to be_success, err
    expect(out).to eq("1\nSitemap: https://example.com/sitemap.xml\n")
  end

  describe "Jekyll's publish rules" do
    files = {
      'event.md' => "---\ntitle: Event\ndate: 2099-01-01\n---\n",
      '_docs/upcoming.md' => "---\ntitle: Upcoming\ndate: 2099-01-01\n---\n",
      '_posts/2099-01-01-later.md' => "---\ntitle: Later\n---\n",
      'draft.md' => "---\ntitle: Draft\npublished: false\n---\n",
      'now.md' => "---\ntitle: Now\ndate: 2001-01-01\n---\n"
    }
    collections = { 'collections' => { 'docs' => { 'output' => true } } }

    it 'leaves out future-dated and unpublished items' do
      build(files, collections)
      expect(locs).to eq(['https://example.com/now.html'])
    end

    it 'lists them when Jekyll publishes them (future: true, unpublished: true)' do
      build(files, collections.merge('future' => true, 'unpublished' => true))
      expect(locs).to contain_exactly(
        'https://example.com/docs/upcoming.html', 'https://example.com/2099/01/01/later.html',
        'https://example.com/event.html', 'https://example.com/draft.html', 'https://example.com/now.html'
      )
    end
  end

  describe 'pages left out' do
    it 'leaves out noindex pages: front matter, or a robots meta tag in the output' do
      build(
        '_layouts/noindex.html' => %(<html><head><meta content="noindex,nofollow" name="ROBOTS"></head><body>{{ content }}</body></html>),
        '_layouts/index.html' => %(<html><head><meta name="robots" content="index, follow"></head><body>noindex</body></html>),
        'a.md' => page('robots' => 'noindex'),
        'b.md' => page('noindex' => 'true'),
        'c.md' => page('layout' => 'noindex'),
        'd.md' => page('layout' => 'index'),
        'e.md' => page('robots' => 'index, follow', 'noindex' => 'false')
      )
      expect(locs).to eq(%w[https://example.com/d.html https://example.com/e.html])
    end

    it 'leaves out redirects' do
      build('a.md' => page('redirect_to' => 'https://example.org/'), 'b.md' => page('redirect_to' => '[/x/]'),
            'c.md' => page('redirect' => '{ to: /x/ }'), 'd.md' => page('redirect_to' => "''"))
      expect(locs).to eq(['https://example.com/d.html'])
    end

    it 'leaves out pages whose canonical URL is another page' do
      build('a.md' => page('canonical_url' => 'https://example.com/b.html'),
            'b.md' => page('canonical_url' => '/b.html'),
            'c/index.md' => page('canonical_url' => 'https://example.com/c/'),
            'd.md' => page('canonical_url' => 'https://example.com/d.html'))
      expect(locs).to eq(%w[https://example.com/b.html https://example.com/d.html https://example.com/c/])
    end
  end

  describe 'pagination' do
    before do
      posts = (1..5).to_h { |n| ["_posts/2024-01-0#{n}-post-#{n}.md", page('title' => "Post #{n}")] }
      build(posts.merge('blog/index.html' => page('title' => 'Blog', 'paginate' => '{ per_page: 2 }'),
                        'tags.html' => page('title' => 'Tags', 'permalink' => '/tags/', 'paginate' => '{ group: tags, per_page: 2 }'),
                        '_posts/2024-01-09-tagged.md' => page('tags' => '[ruby]'),
                        '_layouts/default.html' => '<html><head></head><body>{{ content }}</body></html>'),
            processors: %w[paginate-processor sitemap-processor],
            spaceship: { 'paginate-processor' => { 'seo' => { 'head' => true } } },
            'defaults' => [{ 'scope' => { 'path' => '' }, 'values' => { 'layout' => 'default' } }])
    end

    it 'lists every paginated and group page, made before the sitemap' do
      expect(locs).to include('https://example.com/blog/page/2.html', 'https://example.com/blog/page/3.html',
                              'https://example.com/tags/ruby/', 'https://example.com/tags/page/2.html')
    end

    it 'lists them at the canonical URLs pagination gives them' do
      paginated = @built.site.pages.select { |p| p.respond_to?(:pager) && p.pager }
      canonical = paginated.map { |p| Nokogiri::HTML(p.output).at('link[rel="canonical"]')['href'] }
      expect(canonical.size).to be > 5
      expect(locs.grep(%r{/blog/|/tags/})).to match_array(canonical)
    end
  end

  describe 'include:' do
    it 'lists more URLs, absolute or paths of the site' do
      build({ 'index.md' => page }, options: { 'include' => ['/app/', 'https://shop.example.com/?a=1&b=2'] })
      expect(locs).to eq(%w[https://example.com/ https://example.com/app/ https://shop.example.com/?a=1&b=2])
      expect(@built.output('sitemap.xml')).to include('https://shop.example.com/?a=1&amp;b=2')
    end

    it 'writes a sitemap index when it has sitemaps' do
      build({ 'index.md' => page('last_modified_at' => '2024-05-01 10:00:00 +00:00') },
            options: { 'include' => ['/docs/sitemap.xml', 'https://cdn.example.com/s.xml.gz', '/extra/'] })
      index = xml
      expect(index.root.name).to eq('sitemapindex')
      expect(index.xpath('//sitemap/loc').map(&:text))
        .to eq(%w[https://example.com/sitemap-1.xml https://example.com/docs/sitemap.xml https://cdn.example.com/s.xml.gz])
      expect(index.at('//sitemap/lastmod')&.text).to start_with('2024-05-01')
      expect(locs('sitemap-1.xml')).to eq(%w[https://example.com/ https://example.com/extra/])
      expect(@built.output('robots.txt')).to eq("Sitemap: https://example.com/sitemap.xml\n")
    end

    it 'warns of entries that are not URLs' do
      log = logged { build({ 'index.md' => page }, options: { 'include' => ['relative/path', 3] }) }
      expect(log).to include('_config.yml (jekyll-spaceship: sitemap-processor): include: "relative/path" is not')
      expect(log).to include('include: 3 is not')
      expect(locs).to eq(['https://example.com/'])
    end
  end

  describe 'robots:' do
    it 'false writes no robots.txt' do
      build({ 'index.md' => page }, options: { 'robots' => false })
      expect([written?('sitemap.xml'), written?('robots.txt')]).to eq([true, false])
    end

    it 'a site without url gets a relative Sitemap line, as jekyll-sitemap writes it' do
      build({ 'index.md' => page }, 'url' => nil, 'baseurl' => '/sub')
      expect(@built.output('robots.txt')).to eq("Sitemap: /sub/sitemap.xml\n")
      expect(locs).to eq(['/sub/'])
    end
  end

  describe 'lastmod:' do
    files = {
      'a.md' => "---\nlast_modified_at: 2024-02-02 10:00:00 +00:00\n---\n",
      'b.md' => "---\ntitle: B\n---\n",
      'c.pdf' => '%PDF'
    }

    it 'false writes none' do
      build(files, options: { 'lastmod' => false })
      expect(lastmods.values.uniq).to eq([nil])
    end

    context 'git' do
      def git(dir, *args, date: nil)
        env = date ? { 'GIT_COMMITTER_DATE' => date, 'GIT_AUTHOR_DATE' => date } : {}
        out, err, status = Open3.capture3(env, 'git', '-C', dir, *args)
        raise err unless status.success?

        out
      end

      # a repository with the site in a folder: c.pdf last changed in the
      # second commit; b.md is not committed
      def repository(files)
        root = Dir.mktmpdir('sitemap-git')
        site = File.join(root, 'site')
        FileUtils.mkdir_p(site)
        git(root, 'init', '-q')
        git(root, 'config', 'user.email', 'a@example.com')
        git(root, 'config', 'user.name', 'A')
        File.write(File.join(site, 'a.md'), files['a.md'])
        File.write(File.join(site, 'c.pdf'), '%PDF-1')
        git(root, 'add', '.')
        git(root, 'commit', '-q', '-m', 'one', date: '2023-01-01T10:00:00+00:00')
        File.write(File.join(site, 'c.pdf'), '%PDF-2')
        git(root, 'commit', '-q', '-am', 'two', date: '2023-03-01T10:00:00+00:00')
        File.write(File.join(site, 'b.md'), files['b.md'])
        [root, site]
      end

      def build_in(dir, options)
        reset_spaceship_processors
        site = new_site(dir, 'url' => 'https://example.com',
                             'jekyll-spaceship' => { 'processors' => ['sitemap-processor'], 'sitemap-processor' => options })
        site.process
        @built = SiteHelpers::BuiltSite.new(site, dir)
      end

      it 'uses the last commit of each file, with two git processes for the whole build' do
        root, site = repository(files)
        calls = 0
        allow(Open3).to receive(:capture3).and_wrap_original do |original, *args|
          calls += 1 if args.include?('git')
          original.call(*args)
        end
        build_in(site, 'lastmod' => 'git')
        times = lastmods.transform_values { |t| t && Time.iso8601(t).utc }
        expect(times).to eq(
          # last_modified_at wins; b.md is not committed: as auto (none)
          'https://example.com/a.html' => Time.utc(2024, 2, 2, 10),
          'https://example.com/b.html' => nil,
          'https://example.com/c.pdf' => Time.utc(2023, 3, 1, 10)
        )
        expect(calls).to eq(2)
      ensure
        FileUtils.remove_entry(root) if root
      end

      it 'falls back to auto outside a repository, and says so' do
        dir = Dir.mktmpdir('sitemap-nogit')
        files.each { |name, content| File.write(File.join(dir, name), content) }
        log = logged(:info) { build_in(dir, 'lastmod' => 'git') }
        expect(log).to include('not in a git repository, so lastmod: auto is used')
        expect(lastmods['https://example.com/c.pdf']).not_to be_nil
      end

      it 'falls back to auto in a shallow clone' do
        root, = repository(files)
        clone = Dir.mktmpdir('sitemap-shallow')
        git(clone, 'clone', '-q', '--depth', '1', "file://#{root}", 'repo')
        log = logged(:info) { build_in(File.join(clone, 'repo', 'site'), 'lastmod' => 'git') }
        expect(log).to include('shallow clone')
        expect(Time.iso8601(lastmods['https://example.com/a.html']).utc).to eq(Time.utc(2024, 2, 2, 10))
      ensure
        [root, clone].compact.each { |dir| FileUtils.remove_entry(dir) }
      end
    end
  end

  describe 'hreflang alternates' do
    it 'links the translations of a page to each other' do
      build(
        'en/about.md' => page('lang' => 'en', 'ref' => 'about'),
        'fr/about.md' => page('lang' => 'fr', 'ref' => 'about'),
        'de/about.md' => page('lang' => 'de-CH', 'translation_key' => 'about'),
        'en/solo.md' => page('lang' => 'en', 'ref' => 'solo'),
        'fr/hidden.md' => page('lang' => 'fr', 'ref' => 'solo', 'sitemap' => 'false')
      )
      expect(@built.output('sitemap.xml')).to include('xmlns:xhtml="http://www.w3.org/1999/xhtml"')
      links = xml.xpath('//url').to_h do |url|
        [url.at('loc').text, url.xpath('link[@rel="alternate"]').map { |l| [l['hreflang'], l['href']] }]
      end
      about = [['de-CH', 'https://example.com/de/about.html'], ['en', 'https://example.com/en/about.html'],
               ['fr', 'https://example.com/fr/about.html']]
      expect(links.slice(*about.map(&:last)).values).to all(match_array(about))
      expect(links['https://example.com/en/solo.html']).to eq([])
    end

    it 'adds no xhtml namespace without translations' do
      build('index.md' => page)
      expect(@built.output('sitemap.xml')).not_to include('xhtml')
    end
  end

  describe 'large sites' do
    around do |example|
      Jekyll::Spaceship::Sitemap.limit = 2
      example.run
    ensure
      Jekyll::Spaceship::Sitemap.limit = nil
    end

    it 'writes a sitemap index of numbered sitemaps above the limit' do
      files = (1..5).to_h { |n| ["p#{n}.md", page('last_modified_at' => "2024-01-0#{n} 00:00:00 +00:00")] }
      build(files)
      expect(xml.xpath('//sitemap/loc').map(&:text))
        .to eq(%w[https://example.com/sitemap-1.xml https://example.com/sitemap-2.xml https://example.com/sitemap-3.xml])
      expect(xml.xpath('//sitemap/lastmod').map { |t| Time.iso8601(t.text).utc.day }).to eq([2, 4, 5])
      expect((1..3).flat_map { |n| locs("sitemap-#{n}.xml") }).to eq((1..5).map { |n| "https://example.com/p#{n}.html" })
    end
  end

  describe 'a site file at a numbered sitemap path' do
    around do |example|
      Jekyll::Spaceship::Sitemap.limit = 2
      example.run
    ensure
      Jekyll::Spaceship::Sitemap.limit = nil
    end

    it 'is kept, and the next free name is used' do
      files = (1..5).to_h { |n| ["p#{n}.md", page] }
      log = logged { build(files.merge('sitemap-2.xml' => 'mine')) }
      expect(log).to include('the site has its own /sitemap-2.xml')
      expect(@built.output('sitemap-2.xml')).to eq('mine')
      expect(xml.xpath('//sitemap/loc').map(&:text))
        .to eq(%w[https://example.com/sitemap-1.xml https://example.com/sitemap-3.xml https://example.com/sitemap-4.xml])
      expect(%w[sitemap-1.xml sitemap-3.xml sitemap-4.xml].flat_map { |path| locs(path) })
        .to eq((1..5).map { |n| "https://example.com/p#{n}.html" })
    end
  end

  describe 'split: sections' do
    split = { 'split' => 'sections' }

    def index
      xml.xpath('/sitemapindex/sitemap').to_h { |s| [s.at('loc').text, s.at('lastmod')&.text] }
    end

    # the date as written: a post is dated at midnight in the site's zone
    def day(time)
      Time.iso8601(time).strftime('%F')
    end

    it 'writes a sitemap index of one sitemap per section, each with its newest lastmod' do
      build({
              '_posts/2024-01-02-a.md' => page('title' => 'A'),
              '_posts/2024-03-04-b.md' => page('title' => 'B'),
              'index.md' => page,
              'about.md' => page('last_modified_at' => '2024-06-01 00:00:00 +00:00'),
              'file.pdf' => '%PDF',
              '_docs/guide.md' => page,
              '_notes/kept.md' => page('sitemap' => 'false'),
              '_drafts_out/x.md' => page
            }, 'collections' => { 'docs' => { 'output' => true }, 'notes' => { 'output' => true },
                                  'drafts_out' => { 'output' => false } },
               options: split)
      expect(xml.root.name).to eq('sitemapindex')
      expect(index.keys).to eq(%w[https://example.com/sitemap-posts.xml https://example.com/sitemap-pages.xml
                                  https://example.com/sitemap-docs.xml])
      expect(day(index['https://example.com/sitemap-posts.xml'])).to eq('2024-03-04')
      # the static file's modification time is the newest
      expect(Time.iso8601(index['https://example.com/sitemap-pages.xml'])).to be > Time.utc(2024, 6, 1)
      # an undated document has no lastmod, so neither has its sitemap
      expect(index['https://example.com/sitemap-docs.xml']).to be_nil
      expect(locs('sitemap-posts.xml'))
        .to eq(%w[https://example.com/2024/01/02/a.html https://example.com/2024/03/04/b.html])
      expect(locs('sitemap-pages.xml'))
        .to eq(%w[https://example.com/about.html https://example.com/ https://example.com/file.pdf])
      expect(locs('sitemap-docs.xml')).to eq(%w[https://example.com/docs/guide.html])
      expect(%w[sitemap-notes.xml sitemap-drafts-out.xml sitemap-1.xml].map { |path| written?(path) }).to all(be(false))
      expect(@built.output('robots.txt')).to eq("Sitemap: https://example.com/sitemap.xml\n")
    end

    it 'writes no sitemap for a section without URLs' do
      build({ 'index.md' => page }, options: split)
      expect(index.keys).to eq(%w[https://example.com/sitemap-pages.xml])
      expect(written?('sitemap-posts.xml')).to be(false)
    end

    it 'lists include: URLs with the pages and include: sitemaps in the index' do
      build({ 'index.md' => page },
            options: split.merge('include' => ['/app/', 'https://cdn.example.com/s.xml.gz']))
      expect(index.keys).to eq(%w[https://example.com/sitemap-pages.xml https://cdn.example.com/s.xml.gz])
      expect(locs('sitemap-pages.xml')).to eq(%w[https://example.com/ https://example.com/app/])
    end

    it 'slugs collection names, and gives two that slug the same unique names' do
      log = logged do
        build({ '_my_docs/a.md' => page, '_my-docs/b.md' => page, '_Guides/c.md' => page },
              'collections' => { 'my_docs' => { 'output' => true }, 'my-docs' => { 'output' => true },
                                 'Guides' => { 'output' => true } },
              options: split)
      end
      expect(index.keys).to eq(%w[https://example.com/sitemap-guides.xml https://example.com/sitemap-my-docs.xml
                                  https://example.com/sitemap-my-docs-2.xml])
      expect(locs('sitemap-my-docs.xml')).to eq(%w[https://example.com/my-docs/b.html])
      expect(locs('sitemap-my-docs-2.xml')).to eq(%w[https://example.com/my_docs/a.html])
      expect(log).to include('the sitemaps of `my-docs` and `my_docs` would share the name sitemap-my-docs; ' \
                             '`my_docs` gets sitemap-my-docs-2')
    end

    it "keeps a site's own file at a section's path, and leaves that section out" do
      log = logged do
        build({ '_posts/2024-01-02-a.md' => page, 'index.md' => page, 'sitemap-posts.xml' => 'mine' }, options: split)
      end
      expect(log).to include('the site has its own /sitemap-posts.xml, which is kept; the posts sitemap is not written')
      expect(@built.output('sitemap-posts.xml')).to eq('mine')
      expect(index.keys).to eq(%w[https://example.com/sitemap-pages.xml])
    end

    it 'gets an empty sitemap when nothing is listed' do
      build({ 'index.md' => page('sitemap' => 'false') }, options: split)
      expect(xml.root.name).to eq('urlset')
      expect(locs).to eq([])
    end

    context 'above the limit' do
      around do |example|
        Jekyll::Spaceship::Sitemap.limit = 2
        example.run
      ensure
        Jekyll::Spaceship::Sitemap.limit = nil
      end

      it 'numbers the sitemaps of a large section, skipping a site file at one of their paths' do
        posts = (1..5).to_h { |n| ["_posts/2024-01-0#{n}-p#{n}.md", page] }
        log = logged { build(posts.merge('index.md' => page, 'sitemap-posts-2.xml' => 'mine'), options: split) }
        expect(log).to include('the site has its own /sitemap-posts-2.xml')
        expect(index.keys).to eq(%w[https://example.com/sitemap-posts-1.xml https://example.com/sitemap-posts-3.xml
                                    https://example.com/sitemap-posts-4.xml https://example.com/sitemap-pages.xml])
        expect(index.values.first(3).map { |t| day(t) }).to eq(%w[2024-01-02 2024-01-04 2024-01-05])
        expect(%w[1 3 4].flat_map { |n| locs("sitemap-posts-#{n}.xml") })
          .to eq((1..5).map { |n| "https://example.com/2024/01/0#{n}/p#{n}.html" })
        expect(@built.output('sitemap-posts-2.xml')).to eq('mine')
        expect(written?('sitemap-posts.xml')).to be(false)
      end
    end
  end

  describe 'escaping' do
    it 'writes well-formed XML with escaped URLs and a stylesheet when the site has sitemap.xsl' do
      build('q&a.md' => page('permalink' => '/q&a/<x>/'), 'café.md' => page, 'sitemap.xsl' => '<xsl/>',
            'en.md' => page('lang' => 'en"x', 'ref' => 'k'), 'fr.md' => page('lang' => 'fr', 'ref' => 'k'))
      output = @built.output('sitemap.xml')
      expect(locs).to include('https://example.com/q&a/%3Cx%3E/', 'https://example.com/caf%C3%A9.html')
      expect(output).to include('<loc>https://example.com/q&amp;a/%3Cx%3E/</loc>', 'hreflang="en&quot;x"')
      expect(output).to include('<?xml-stylesheet type="text/xsl" href="https://example.com/sitemap.xsl"?>')
    end
  end

  describe 'config' do
    it 'warns once per build of unknown options and bad values, naming _config.yml' do
      log = logged do
        build({ 'index.md' => page }, options: { 'priority' => 1, 'lastmod' => 'mtime', 'robots' => 'yes' })
      end
      source = '_config.yml (jekyll-spaceship: sitemap-processor)'
      expect(log).to include("#{source}: unknown option `priority` is ignored")
      expect(log).to include("#{source}: lastmod must be auto, git or false, not \"mtime\"; auto is used")
      expect(log).to include("#{source}: robots must be true or false, not \"yes\"; true is used")
      expect(log.scan('unknown option').size).to eq(1)
    end

    it 'warns once of a split that is not sections, and writes one sitemap' do
      log = logged { build({ 'index.md' => page }, options: { 'split' => 'tags' }) }
      expect(log).to include('_config.yml (jekyll-spaceship: sitemap-processor): ' \
                             'split must be sections or none, not "tags"; none is used')
      expect(log.scan('split must be').size).to eq(1)
      expect(locs).to eq(['https://example.com/'])
    end

    it 'takes split: none or false without a warning' do
      [false, 'none'].each do |value|
        log = logged { build({ 'index.md' => page }, options: { 'split' => value }) }
        expect(log).not_to include('split')
        expect(locs).to eq(['https://example.com/'])
        @built.cleanup
      end
      @built = nil
    end

    it 'warns of an include that is not a list' do
      log = logged { build({ 'index.md' => page }, options: { 'include' => '/app/' }) }
      expect(log).to include('include must be a list of URLs, not "/app/"')
      expect(locs).to eq(['https://example.com/'])
    end

    it 'does nothing without sitemap-processor in the processors list' do
      build({ 'index.md' => page }, processors: ['table-processor'])
      expect([written?('sitemap.xml'), written?('robots.txt')]).to eq([false, false])
    end
  end

  describe 'rebuilds' do
    it 'writes the same files when the site is processed again' do
      build('index.md' => page, 'about.md' => page)
      first = [@built.output('sitemap.xml'), @built.output('robots.txt')]
      @built.site.process
      expect([@built.output('sitemap.xml'), @built.output('robots.txt')]).to eq(first)
      expect(@built.site.pages.count { |p| p.url == '/sitemap.xml' }).to eq(1)
    end
  end

  describe 'a few thousand pages' do
    # Measured: 3,000 static pages and 1,000 rendered pages take about
    # 0.1 s in the sitemap (one pass over the items, no process per file).
    it 'lists them all in one pass' do
      files = (1..3000).to_h { |n| ["s/#{n}-page.html", 'x'] }
      files.merge!((1..1000).to_h { |n| ["p/#{n}.md", page] })
      build(files)
      defaults = Jekyll::Spaceship::SitemapProcessor.config
      started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      Jekyll::Spaceship::Sitemap::Entries.new(
        @built.site, Jekyll::Spaceship::Sitemap::Settings.new(defaults, defaults, Jekyll::Spaceship::Sitemap.logger),
        Jekyll::Spaceship::Sitemap::Filters.new(@built.site),
        Jekyll::Spaceship::Sitemap::Lastmod.new(@built.site, :auto, nil)
      ).to_a
      elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - started
      expect(locs.size).to eq(4000)
      expect(elapsed).to be < 5
    end
  end
end
