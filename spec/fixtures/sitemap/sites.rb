# frozen_string_literal: true

# Sites built by the sitemap golden spec (spec/integration/
# sitemap_golden_spec.rb) and by generate.rb, which builds the same sites
# with jekyll-sitemap and records its sitemap.xml and robots.txt in
# golden/. Plain Ruby, no RSpec: generate.rb loads it without the suite.
#
# Builds are reproducible: every date has its offset, the site time is
# fixed and every file gets the same modification time (the lastmod of
# static files). Dates are written in the local time zone, so the spec
# compares them as times; generate.rb records them in UTC.
module SitemapGolden
  TIME = '2024-06-01 12:00:00 +0000'
  MTIME = Time.utc(2024, 5, 1, 8, 30, 0)

  def self.page(front, body = "Body.\n")
    yaml = front.map { |k, v| "#{k}: #{v}" }.join("\n")
    "---\n#{yaml}\n---\n#{body}"
  end

  STATIC = {
    # static files: listed with the html and pdf extensions only
    'legacy.html' => "<p>A static page.</p>\n",
    'old/page.htm' => "<p>Old.</p>\n",
    'static/index.html' => "<p>A static folder index.</p>\n",
    'assets/manual.pdf' => "%PDF-1.4\n",
    'assets/style.css' => "body {}\n",
    'assets/logo.png' => 'png',
    'errors/404.html' => "<p>Static 404.</p>\n",
    'private/secret.pdf' => "%PDF-1.4\n"
  }.freeze

  SITES = {
    # posts, pages, collections with and without output, static files,
    # `sitemap: false`, a 404 page, index.html paths, last_modified_at, and
    # the pages jekyll-sitemap lists but should not (see the deviations)
    'complete' => {
      'config' => {
        'url' => 'https://example.com',
        'collections' => { 'docs' => { 'output' => true }, 'notes' => { 'output' => false },
                           'authors' => {} },
        'defaults' => [{ 'scope' => { 'path' => 'private' }, 'values' => { 'sitemap' => false } }]
      },
      'files' => STATIC.merge(
        '_posts/2024-01-01-first.md' => page('title' => 'First', 'date' => "'2024-01-01 09:00:00 +01:00'"),
        '_posts/2024-02-01-second.md' => page('title' => 'Second', 'date' => "'2024-02-01 00:00:00 +00:00'",
                                              'last_modified_at' => '2024-03-05 10:00:00 +02:00'),
        '_posts/2024-02-10-hidden.md' => page('title' => 'Hidden', 'sitemap' => 'false'),
        'index.html' => page('title' => 'Home'),
        'about.md' => page('title' => 'About', 'permalink' => '/about/', 'last_modified_at' => '2024-04-01 00:00:00 +00:00'),
        'contact/index.html' => page('title' => 'Contact'),
        'blog/index.md' => page('title' => 'Blog'),
        'plain.html' => page('title' => 'Plain'),
        'excluded.md' => page('title' => 'Excluded', 'sitemap' => 'false'),
        '404.html' => page('title' => 'Not found', 'permalink' => '/404.html'),
        'feed.xml' => page({ 'layout' => 'null' }, "<feed></feed>\n"),
        'data.json' => page({}, "{}\n"),
        'style.scss' => page({}, "a { b: c; }\n"),
        '_docs/guide.md' => page('title' => 'Guide'),
        '_docs/release.md' => page('title' => 'Release', 'date' => '2024-01-15 12:00:00 -05:00'),
        '_docs/private.md' => page('title' => 'Private', 'sitemap' => 'false'),
        '_docs/index.md' => page('title' => 'Docs index', 'permalink' => '/docs/'),
        '_docs/attachment.pdf' => "%PDF-1.4\n",
        '_notes/one.md' => page('title' => 'Note'),
        # a collection without `output`: its documents are not written
        '_authors/ann.md' => page('title' => 'Ann'),
        # deviations: listed by jekyll-sitemap, left out by spaceship
        'moved.md' => page('title' => 'Moved', 'redirect_to' => 'https://example.org/moved/'),
        'draft-page.md' => page('title' => 'Draft', 'robots' => 'noindex, follow'),
        'hidden-page.md' => page('title' => 'Hidden page', 'noindex' => 'true'),
        'copy.md' => page('title' => 'Copy', 'canonical_url' => 'https://example.com/about/'),
        'event.md' => page('title' => 'Event', 'date' => '2099-01-01'),
        '_docs/upcoming.md' => page('title' => 'Upcoming', 'date' => '2099-01-01'),
        # a page's own date: no lastmod with jekyll-sitemap
        'dated.md' => page('title' => 'Dated', 'date' => '2024-02-20 00:00:00 +00:00')
      )
    },
    # baseurl, pretty permalinks and URLs that need escaping
    'baseurl' => {
      'config' => { 'url' => 'https://example.org', 'baseurl' => '/blog', 'permalink' => 'pretty' },
      'files' => {
        '_posts/2024-01-01-hello-world.md' => page('title' => 'Hello', 'date' => '2024-01-01 00:00:00 +00:00'),
        '_posts/2024-01-02-q-and-a.md' => page('title' => 'Q&A', 'permalink' => '/q&a/',
                                               'date' => '2024-01-02 00:00:00 +00:00'),
        'index.html' => page('title' => 'Home'),
        'about.md' => page('title' => 'About'),
        'café.md' => page('title' => 'Café'),
        'docs/manual.pdf' => "%PDF-1.4\n"
      }
    },
    # no url: relative URLs; the site's own sitemap.xml and robots.txt are kept
    'own-files' => {
      'config' => {},
      'files' => {
        'index.html' => page('title' => 'Home'),
        'about.md' => page('title' => 'About'),
        'sitemap.xml' => page({ 'layout' => 'null' }, "<urlset>own</urlset>\n"),
        'robots.txt' => "User-agent: *\nDisallow:\n"
      }
    },
    # only robots.txt is the site's own
    'own-robots' => {
      'config' => { 'url' => 'https://example.net' },
      'files' => {
        'index.md' => page('title' => 'Home'),
        'robots.txt' => page({ 'layout' => 'null' }, "User-agent: *\nAllow: /\n")
      }
    }
  }.freeze

  def self.sites
    SITES
  end

  def self.config(site)
    { 'time' => TIME }.merge(site['config'])
  end

  # Writes the site's files into dir with the same modification time
  def self.write(site, dir)
    site['files'].each do |path, content|
      file = File.join(dir, path)
      FileUtils.mkdir_p(File.dirname(file))
      File.write(file, content)
      File.utime(MTIME, MTIME, file)
    end
  end

  # The written sitemap.xml and robots.txt (nil when not written)
  def self.outputs(dest)
    %w[sitemap.xml robots.txt].to_h do |name|
      path = File.join(dest, name)
      [name, File.exist?(path) ? File.read(path) : nil]
    end
  end
end
