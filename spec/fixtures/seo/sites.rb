# frozen_string_literal: true

require 'fileutils'

# Sites built by the SEO golden spec (spec/integration/seo_golden_spec.rb)
# and by generate.rb, which builds the same sites with jekyll-seo-tag (and
# jekyll-paginate, for the paginator) and records every page it writes in
# golden/. Plain Ruby, no RSpec: generate.rb loads it without the suite.
#
# Builds are reproducible: every date has its offset and the site time is
# fixed.
module SeoGolden
  TIME = '2024-06-01 12:00:00 +0000'

  LAYOUT = <<~HTML
    <!DOCTYPE html>
    <html><head>
    <meta charset="utf-8">
    {% seo %}
    </head><body>{{ content }}</body></html>
  HTML

  # a theme writing its own title
  OWN_TITLE = <<~HTML
    <!DOCTYPE html>
    <html><head>
    <meta charset="utf-8">
    <title>Own: {{ page.title }}</title>
    {% seo title=false %}
    </head><body>{{ content }}</body></html>
  HTML

  # the home page of jekyll-paginate
  HOME = <<~HTML
    ---
    layout: default
    ---
    {% for post in paginator.posts %}<p>{{ post.title }}</p>{% endfor %}
  HTML

  AUTHORS = <<~YAML
    ann:
      name: Ann Author
      twitter: "@ann_writes"
      url: https://example.com/ann/
    carl:
      name: Carl Coder
  YAML

  def self.page(front, body = "Body.\n")
    yaml = front.map { |k, v| "#{k}: #{v}" }.join("\n")
    "---\n#{yaml}\n---\n#{body}"
  end

  def self.post(date, slug, front = {}, body = "Post #{slug}.\n")
    ["_posts/#{date[0, 10]}-#{slug}.md", page({ 'title' => slug.capitalize, 'date' => "'#{date}'" }.merge(front), body)]
  end

  DEFAULTS = [{ 'scope' => { 'path' => '' }, 'values' => { 'layout' => 'default' } }].freeze

  SITES = {
    # every key jekyll-seo-tag reads
    'complete' => {
      'config' => {
        'url' => 'https://example.com',
        'title' => 'Spaceship "Blog" & news',
        'tagline' => 'Notes from orbit',
        'description' => 'A blog of *launches*, landings & the rest',
        'lang' => 'en-GB',
        'author' => { 'name' => 'Site Owner', 'twitter' => 'owner', 'url' => 'https://example.com/owner/' },
        'social' => { 'name' => 'Spaceship Org', 'links' => ['https://github.com/spaceship', 'https://twitter.com/spaceship'] },
        'twitter' => { 'username' => '@spaceship', 'card' => 'summary' },
        'facebook' => { 'admins' => '1234', 'publisher' => 'https://facebook.com/spaceship', 'app_id' => '5678' },
        'logo' => '/assets/logo.png',
        'webmaster_verifications' => {
          'google' => 'g-code', 'bing' => 'b-code', 'alexa' => 'a-code', 'yandex' => 'y-code',
          'baidu' => 'bd-code', 'facebook' => 'f-code'
        },
        'collections' => { 'docs' => { 'output' => true } },
        'paginate' => 2,
        'defaults' => DEFAULTS
      },
      'files' => [
        ['_layouts/default.html', LAYOUT],
        ['_layouts/own-title.html', OWN_TITLE],
        ['_data/authors.yml', AUTHORS],
        ['index.html', HOME],
        post('2024-01-01 09:00:00 +01:00', 'described',
             'description' => "'A **described** post & more'", 'image' => 'cover.png', 'author' => 'ann'),
        post('2024-01-05 10:00:00 +00:00', 'html-title',
             'title' => %('<em>Bold</em> & "quoted" title'), 'authors' => '[carl]',
             'image' => '{ path: /img/wide.png, width: 1200, height: 630, alt: "A wide <picture>" }',
             'last_modified_at' => "'2024-02-01 08:00:00 -05:00'", 'twitter' => '{ card: summary_large_image }'),
        post('2024-01-10 08:30:00 -05:00', 'seo-map',
             'author' => '{ name: Bob, twitter: bobby, url: "https://bob.example.com/" }',
             'seo' => '{ name: Bob’s post, type: NewsArticle, links: ["https://bob.example.com/x"], ' \
                      'date_modified: "2024-03-01 10:00:00 +02:00" }',
             'image' => 'https://cdn.example.com/x.png'),
        post('2024-01-15 12:00:00 +00:00', 'excerpt', { 'author' => '"Carl Coder"' },
             "The first paragraph is the excerpt, short.\n\nThe second paragraph.\n"),
        post('2024-01-20 12:00:00 +00:00', 'plain', 'author' => 'carl', 'title_category' => 'Guides'),
        ['_docs/guide.md', page('title' => 'Guide', 'description' => 'How to fly')],
        ['_docs/dated.md', page('title' => 'Dated doc', 'description' => 'A dated document',
                                'date' => "'2024-02-02 00:00:00 +00:00'")],
        ['about.md', page({ 'title' => 'About', 'permalink' => '/about/' }, "We build ships.\n")],
        ['canonical.md', page('title' => 'Copy', 'description' => 'A copy',
                              'canonical_url' => 'https://example.org/original/')],
        ['french.md', page('title' => 'Bonjour', 'description' => 'Une page', 'lang' => 'fr', 'locale' => 'fr-FR',
                           'image' => 'pics/fr.png')],
        ['organization.md', page('title' => 'Org', 'description' => 'Who we are',
                                 'seo' => '{ name: Spaceship Inc, type: Organization, links: ["https://ex.org"] }')],
        ['own-title.md', page('title' => 'Owned', 'description' => 'Own title', 'layout' => 'own-title')],
        ['dated-page.md', page('title' => 'Event', 'description' => 'An event', 'date' => "'2024-03-03 10:00:00 +00:00'")],
        ['undescribed.md', page({ 'title' => 'Undescribed' }, "The first words of this page.\n\n![Pic](/img/pic.png)\n")],
        ['assets/logo.png', 'png']
      ].to_h
    },
    # a baseurl and no url: root-relative URLs, no canonical
    'baseurl' => {
      'config' => {
        'baseurl' => '/blog', 'name' => 'Named site', 'author' => 'Site Author', 'defaults' => DEFAULTS,
        'google_site_verification' => 'old-code'
      },
      'files' => [
        ['_layouts/default.html', LAYOUT],
        ['index.md', page('title' => 'Welcome')],
        post('2024-04-01 00:00:00 +00:00', 'one', 'image' => 'one.png', 'description' => 'One'),
        ['page.md', page('title' => 'Page', 'description' => 'A page', 'image' => '/p.png')]
      ].to_h
    },
    # nothing configured
    'minimal' => {
      'config' => { 'defaults' => DEFAULTS },
      'files' => [
        ['_layouts/default.html', LAYOUT],
        ['index.md', page('description' => 'Home only')],
        ['page.md', page('title' => 'Page', 'description' => 'A page')],
        post('2024-05-01 00:00:00 +00:00', 'post', 'description' => 'A post')
      ].to_h
    }
  }.freeze

  def self.sites
    SITES
  end

  def self.config(site)
    { 'time' => TIME }.merge(site['config'])
  end

  # files: { path => content }, the site's by default
  def self.write(site, dir, files = site['files'])
    files.each do |path, content|
      file = File.join(dir, path)
      FileUtils.mkdir_p(File.dirname(file))
      File.write(file, content)
    end
  end

  # Every HTML page written: { path under _site => content }
  def self.outputs(dest)
    Dir.glob('**/*.html', base: dest).sort.to_h { |path| [path, File.read(File.join(dest, path))] }
  end
end
