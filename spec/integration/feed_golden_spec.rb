# frozen_string_literal: true

require 'nokogiri'
require 'uri'
require_relative '../fixtures/feed/sites'
require_relative '../fixtures/paginate/sites'

# Switching from jekyll-feed is removing the gem and adding feed-processor:
# for the same site, jekyll-spaceship writes the same feeds at the same
# paths, with the same feed and entry ids, links, titles, dates, authors,
# categories, summaries, images and content, the same entries in the same
# order, as what jekyll-feed wrote, recorded in spec/fixtures/feed/golden
# by generate.rb. A feed the site has itself is kept byte for byte.
#
# Compared as parsed XML: whitespace, and dates as times (the time zone
# they are written in is the machine's). The feed's own <updated> is the
# build time in jekyll-feed, so it is left out here (spaceship writes the
# newest entry's: see feed_spec.rb). Content is compared as parsed HTML.
#
# The deviations below are applied to the recorded feeds; each one fixes
# something jekyll-feed gets wrong.
RSpec.describe 'feed compatibility (golden)' do
  include SiteHelpers

  FEED_GOLDEN_DIR = File.expand_path("../fixtures/feed/golden/jekyll-#{Jekyll::VERSION.split('.').first}", __dir__)

  # a deviation must change something, or it is stale
  def self.entry!(feed, id)
    feed['entries'].find { |entry| entry['id'] == id } || raise("#{id} is not in the golden feed")
  end

  def self.drop!(feed, *ids)
    ids.each { |id| entry!(feed, id) }
    feed['entries'].reject! { |entry| ids.include?(entry['id']) }
  end

  # Applied to every recorded feed
  FEED_DEVIATIONS_ALL = lambda do |feed|
    # Relative URLs in content are made absolute (against the entry's
    # URL): readers that ignore xml:base showed broken links and images.
    feed['entries'].each { |entry| entry['content'] &&= absolute(entry['content'], entry['link']) }
  end

  FEED_DEVIATIONS = {
    'complete' => lambda do |feeds|
      # Jekyll does not write a future-dated document (future: false), nor
      # the documents of a collection without output: their links were 404s.
      drop!(feeds['feed/docs.xml'], 'https://example.com/docs/later')
      drop!(feeds['feed/notes.xml'], 'https://example.com/notes/one')
      # An author map without a name gave a Ruby hash as the name.
      %w[feed.xml].each do |path|
        entry = entry!(feeds[path], 'https://example.com/2024/02/20/excerpt')
        raise 'stale' unless entry['author'][0].include?('twitter')

        entry['author'] = ['', nil, nil]
      end
      # A tag feed is titled with its tag, as a category feed is with its
      # category: every tag feed had the site title alone.
      %w[go ruby].each { |tag| feeds["feed/by_tag/#{tag}.xml"]['title'] += " | #{tag}" }
    end,
    'paths' => lambda do |feeds|
      %w[jekyll ruby_2].each { |tag| feeds["tags/#{tag}.xml"]['title'] += " | #{tag}" }
      # A post's `feed: { excerpt_only: false }` wins over the site's true,
      # as jekyll-feed documents; its `default` filter read false as unset.
      %w[updates.atom].each do |path|
        entry = entry!(feeds[path], 'https://example.org/blog/2024/01/05/full')
        raise 'stale' unless entry['content'].nil?

        entry['content'] = '<p>Post full.</p>'
        entry['base'] = entry['link']
      end
    end
  }.freeze

  def self.absolute(html, base)
    fragment = Nokogiri::HTML5.fragment(html)
    fragment.css('[href], [src]').each do |node|
      %w[href src].each { |name| node[name] = resolve(base, node[name]) if node[name] }
    end
    fragment.to_html
  end

  # a site without url has relative links: resolved as paths
  def self.resolve(base, ref)
    return URI.join(base, ref).to_s if base.include?('://')

    URI.join("http://host#{base}", ref).to_s.delete_prefix('http://host')
  end

  def self.parse(xml)
    doc = Nokogiri::XML(xml) { |config| config.strict }
    stylesheet = doc.children.find { |node| node.processing_instruction? && node.name == 'xml-stylesheet' }
    doc.remove_namespaces!
    feed = doc.at('/feed')
    {
      'stylesheet' => stylesheet&.content,
      'lang' => feed['lang'],
      'generator' => text(feed, 'generator'),
      'links' => feed.xpath('link').map { |link| link.attributes.transform_values(&:value) },
      'id' => text(feed, 'id'),
      'title' => text(feed, 'title'),
      'subtitle' => text(feed, 'subtitle'),
      'icon' => text(feed, 'icon'),
      'logo' => text(feed, 'logo'),
      'author' => author(feed),
      'entries' => feed.xpath('entry').map { |entry| entry(entry) }
    }
  end

  def self.entry(entry)
    link = entry.at('link')
    {
      'lang' => entry['lang'],
      'title' => text(entry, 'title'),
      'link' => link['href'],
      'link_title' => link['title'],
      'published' => time(text(entry, 'published')),
      'updated' => time(text(entry, 'updated')),
      'id' => text(entry, 'id'),
      'base' => entry.at('content')&.[]('base'),
      'content' => entry.at('content') && html(entry.at('content').text),
      'author' => author(entry),
      'categories' => entry.xpath('category').map { |category| category['term'] },
      'summary' => text(entry, 'summary'),
      'images' => entry.xpath('thumbnail | content[@medium]').map { |node| node['url'] }
    }
  end

  def self.text(node, name)
    node.at(name)&.text&.strip
  end

  def self.author(node)
    author = node.at('author')
    author && %w[name email uri].map { |name| text(author, name) }
  end

  def self.time(value)
    value && Time.iso8601(value).utc.iso8601
  end

  def self.html(content)
    Nokogiri::HTML5.fragment(content.strip).to_html
  end

  FeedGolden.sites.each do |name, site|
    context name do
      before(:all) do
        config = FeedGolden.config(site).merge('jekyll-spaceship' => { 'processors' => ['feed-processor'] })
        dir = @dir = Dir.mktmpdir('feed-golden')
        FeedGolden.write(site, dir)
        reset_spaceship_processors
        @site = new_site(dir, config)
        PaginateGolden.sorted_entries { @site.process }
        @actual = FeedGolden.outputs(File.join(dir, '_site'))
        golden_dir = File.join(FEED_GOLDEN_DIR, name)
        @golden = Dir.glob('**/*', base: golden_dir).select { |f| File.file?(File.join(golden_dir, f)) }
                     .to_h { |f| [f, File.read(File.join(golden_dir, f))] }
      end

      after(:all) { FileUtils.remove_entry(@dir) }

      it 'writes the same feeds at the same paths' do
        expect(@actual.keys.sort).to eq(@golden.keys.sort)
      end

      it 'keeps the feeds the site has itself' do
        own = @golden.keys.select { |path| site['files'].key?(path) }
        expect(own.to_h { |path| [path, @actual[path]] }).to eq(own.to_h { |path| [path, @golden[path]] })
      end

      it 'writes feeds with the same ids, entries, links, titles, dates, authors and content' do
        paths = @golden.keys.reject { |path| site['files'].key?(path) }
        golden = paths.to_h { |path| [path, self.class.parse(@golden[path])] }
        golden.each_value { |feed| FEED_DEVIATIONS_ALL.call(feed) }
        FEED_DEVIATIONS[name]&.then { |fix| self.class.instance_exec(golden, &fix) }
        actual = paths.to_h { |path| [path, self.class.parse(@actual[path])] }
        paths.each { |path| expect([path, actual[path]]).to eq([path, golden[path]]) }
      end
    end
  end
end
