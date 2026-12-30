# frozen_string_literal: true

# Sites built by the feed golden spec (spec/integration/feed_golden_spec.rb)
# and by generate.rb, which builds the same sites with jekyll-feed and
# records every feed it writes in golden/. Plain Ruby, no RSpec:
# generate.rb loads it without the suite.
#
# Builds are reproducible: every date has its offset and the site time is
# fixed. No two items of a feed share a date, as jekyll-feed's sort does
# not keep the order of equal dates.
module FeedGolden
  TIME = '2024-06-01 12:00:00 +0000'

  def self.page(front, body = "Body.\n")
    yaml = front.map { |k, v| "#{k}: #{v}" }.join("\n")
    "---\n#{yaml}\n---\n#{body}"
  end

  def self.post(date, slug, front = {}, body = "Post #{slug}.\n")
    ["_posts/#{date[0, 10]}-#{slug}.md", page({ 'title' => slug.capitalize, 'date' => "'#{date}'" }.merge(front), body)]
  end

  # relative links and images, and a CDATA end inside the content
  LINKS = <<~MARKDOWN
    Read [the about page](/about/), [a sibling](sibling.html) and [a part](#part).

    ![Logo](/assets/logo.png)

    Code: `a]]>b`
  MARKDOWN

  EXCERPT = <<~MARKDOWN
    The **first** paragraph, the excerpt.

    The second paragraph.
  MARKDOWN

  AUTHORS = <<~YAML
    ann:
      name: Ann Author
      email: ann@example.com
      uri: https://example.com/ann/
    carl:
      name: Carl
  YAML

  SITES = {
    # posts with every field jekyll-feed reads, categories, tags,
    # collections with category feeds, a limit, icon, logo and stylesheet
    'complete' => {
      'config' => {
        'url' => 'https://example.com',
        'title' => 'Spaceship "Blog" -- news',
        'description' => 'Posts & notes',
        'lang' => 'en',
        'author' => { 'name' => 'Site Owner', 'email' => 'owner@example.com', 'uri' => 'https://example.com/' },
        'collections' => { 'docs' => { 'output' => true }, 'notes' => { 'output' => false } },
        'feed' => {
          'posts_limit' => 6,
          'icon' => '/icon.png',
          'logo' => 'https://cdn.example.com/logo.png',
          'categories' => ['news'],
          'tags' => { 'except' => ['skip'] },
          'collections' => { 'docs' => { 'categories' => ['guides'] }, 'notes' => {} }
        }
      },
      'files' => [
        post('2024-01-01 09:00:00 +01:00', 'first', { 'tags' => '[ruby]', 'categories' => '[news]' }, LINKS),
        post('2024-01-05 10:00:00 +00:00', 'quotes',
             'title' => %('"Quotes" and it''s <em>marked</em>'), 'description' => "'A **described** post'",
             'author' => 'ann', 'tags' => '[ruby, go]'),
        post('2024-01-10 08:30:00 -05:00', 'excerpt-only',
             'feed' => '{ excerpt_only: true }', 'image' => '/img/cover.png', 'lang' => 'fr',
             'author' => '{ name: Bob, email: bob@example.com }'),
        post('2024-01-15 12:00:00 +00:00', 'authors',
             'authors' => '[carl, ann]', 'image' => '{ path: "https://cdn.example.com/x.png" }',
             'category' => 'news', 'tags' => '["machine learning", skip]'),
        post('2024-02-01 00:00:00 +00:00', 'updated', 'last_modified_at' => "'2024-03-01 10:00:00 +02:00'"),
        post('2024-02-10 00:00:00 +00:00', 'flagged', 'draft' => 'true'),
        post('2024-02-20 00:00:00 +00:00', 'excerpt', { 'author' => '{ twitter: dee }' }, EXCERPT),
        post('2024-03-01 00:00:00 +00:00', 'dashes', 'title' => "'Dashes -- and ... dots'", 'tags' => '[go]'),
        post('2099-01-01 00:00:00 +00:00', 'future'),
        post('2024-03-10 00:00:00 +00:00', 'hidden', 'published' => 'false'),
        ['_docs/guide.md', page('title' => 'Guide', 'date' => "'2024-01-20 00:00:00 +00:00'", 'categories' => '[guides]')],
        ['_docs/setup.md', page('title' => 'Setup', 'date' => "'2024-02-15 00:00:00 +00:00'")],
        # deviations: jekyll-feed lists documents Jekyll does not write
        ['_docs/later.md', page('title' => 'Later', 'date' => "'2099-01-01 00:00:00 +00:00'")],
        ['_notes/one.md', page('title' => 'Note', 'date' => "'2024-01-02 00:00:00 +00:00'")],
        ['_data/authors.yml', AUTHORS],
        ['index.md', page('title' => 'Home')],
        ['about.md', page('title' => 'About', 'permalink' => '/about/')],
        ['assets/logo.png', 'png'],
        ['feed.xslt.xml', "<xsl/>\n"]
      ].to_h
    },
    # nothing configured: no url, title or author
    'minimal' => {
      'config' => {},
      'files' => [
        post('2024-01-01 00:00:00 +00:00', 'one', {}, LINKS),
        post('2024-01-02 00:00:00 +00:00', 'two'),
        ['index.md', page('title' => 'Home')]
      ].to_h
    },
    # a feed path, baseurl, pretty permalinks, `name`, a string author,
    # excerpt_only, tag feeds with only: and path:, a collection feed, and
    # a feed the site has itself
    'paths' => {
      'config' => {
        'url' => 'https://example.org', 'baseurl' => '/blog', 'permalink' => 'pretty', 'name' => 'Named site',
        'author' => 'Site Author',
        'collections' => { 'changes' => { 'output' => true }, 'releases' => { 'output' => true } },
        'feed' => {
          'path' => '/updates.atom', 'excerpt_only' => true,
          'tags' => { 'only' => %w[jekyll ruby_2], 'path' => '/tags/' },
          'collections' => %w[changes releases]
        }
      },
      'files' => [
        post('2024-01-01 00:00:00 +00:00', 'hello', 'tags' => '[jekyll, ruby_2, other]'),
        post('2024-01-02 00:00:00 +00:00', 'world', 'tags' => '[jekyll]', 'author' => 'Post Author'),
        # deviation: jekyll-feed reads `false` as unset, so the site's true wins
        post('2024-01-05 00:00:00 +00:00', 'full', 'feed' => '{ excerpt_only: false }'),
        ['_changes/v1.md', page('title' => 'v1', 'date' => "'2024-01-03 00:00:00 +00:00'")],
        ['_releases/r1.md', page('title' => 'r1', 'date' => "'2024-01-04 00:00:00 +00:00'")],
        ['feed/releases.xml', page({ 'layout' => 'null' }, "<feed>own</feed>\n")],
        ['index.md', page('title' => 'Home')]
      ].to_h
    },
    # the site's own feed.xml is kept
    'own-feed' => {
      'config' => { 'url' => 'https://example.net' },
      'files' => {
        'index.md' => page('title' => 'Home'),
        'feed.xml' => page({ 'layout' => 'null' }, "<feed>own</feed>\n"),
        '_posts/2024-01-01-one.md' => page('title' => 'One')
      }
    }
  }.freeze

  def self.sites
    SITES
  end

  def self.config(site)
    { 'time' => TIME }.merge(site['config'])
  end

  def self.write(site, dir)
    site['files'].each do |path, content|
      file = File.join(dir, path)
      FileUtils.mkdir_p(File.dirname(file))
      File.write(file, content)
    end
  end

  # Every feed written: { path under _site => content }; the stylesheet
  # and sitemap are not feeds
  def self.outputs(dest)
    Dir.glob('**/*.{xml,atom}', base: dest).sort.reject { |path| path.end_with?('xslt.xml', 'sitemap.xml') }
       .to_h { |path| [path, File.read(File.join(dest, path))] }
  end
end
