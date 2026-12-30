# frozen_string_literal: true

require 'nokogiri'
require_relative '../fixtures/sitemap/sites'
require_relative '../fixtures/paginate/sites'

# Switching from jekyll-sitemap is removing the gem: for the same site,
# jekyll-spaceship lists the same URLs in the same order with the same
# lastmod values, and writes the same robots.txt, as what jekyll-sitemap
# wrote, recorded in spec/fixtures/sitemap/golden by generate.rb. Only
# insignificant whitespace is normalised, and lastmod values are compared
# as times (the time zone they are written in is the machine's).
#
# The deviations below are applied to the recorded values; each one leaves
# out or corrects a URL jekyll-sitemap got wrong.
RSpec.describe 'sitemap compatibility (golden)' do
  include SiteHelpers

  SITEMAP_GOLDEN_DIR = File.expand_path("../fixtures/sitemap/golden/jekyll-#{Jekyll::VERSION.split('.').first}", __dir__)

  def self.drop(golden, *locs)
    locs.each { |loc| expect_listed!(golden, loc) }
    golden.reject! { |loc, _| locs.include?(loc) }
  end

  # a deviation must change something, or it is stale
  def self.expect_listed!(golden, loc)
    raise "#{loc} is not in the golden sitemap" unless golden.any? { |l, _| l == loc }
  end

  SITEMAP_DEVIATIONS = {
    'complete' => lambda do |golden|
      # Jekyll does not write a future-dated document (`future: false`);
      # its URL was a 404. A page with a future `date` is left out too.
      drop(golden, 'https://example.com/docs/upcoming.html', 'https://example.com/event.html')
      # noindex pages (`robots: noindex, follow`, `noindex: true`): asking
      # search engines to index what they are told not to is an error in
      # Search Console
      drop(golden, 'https://example.com/draft-page.html', 'https://example.com/hidden-page.html')
      # a page whose canonical URL is another page's is a duplicate
      drop(golden, 'https://example.com/copy.html')
      # a redirect (`redirect_to`) is not a page to index
      drop(golden, 'https://example.com/moved.html')
      # a page's own `date` is its lastmod when it has no last_modified_at
      golden.find { |loc, _| loc == 'https://example.com/dated.html' }[1] = utc('2024-02-20T00:00:00+00:00')
      if Jekyll::VERSION >= '4'
        # Jekyll 4 gives an undated document the build time as its date,
        # so its lastmod changed on every build; it has none, as on Jekyll 3
        %w[docs/guide.html docs/].each { |path| golden.find { |loc, _| loc == "https://example.com/#{path}" }[1] = nil }
        # a static file of a collection is listed at the URL it is written
        # to, not at its source path
        golden.find { |loc, _| loc.end_with?('/_docs/attachment.pdf') }[0] = 'https://example.com/docs/attachment.pdf'
      end
    end
  }.freeze

  # [[loc, lastmod]] in order; lastmod in UTC, as the dates are written
  # in the local time zone
  def self.entries(xml)
    doc = Nokogiri::XML(xml) { |config| config.strict }
    doc.remove_namespaces!
    doc.xpath('/urlset/url').map { |url| [url.at('loc').text.strip, utc(url.at('lastmod')&.text&.strip)] }
  end

  def self.utc(lastmod)
    lastmod && Time.iso8601(lastmod).utc.iso8601
  end

  def self.squish(text)
    text&.gsub(/\s+/, ' ')&.strip
  end

  SitemapGolden.sites.each do |name, site|
    context name do
      before(:all) do
        config = SitemapGolden.config(site).merge('jekyll-spaceship' => { 'processors' => ['sitemap-processor'] })
        dir = Dir.mktmpdir('sitemap-golden')
        SitemapGolden.write(site, dir)
        reset_spaceship_processors
        @site = new_site(dir, config)
        PaginateGolden.sorted_entries { @site.process }
        @dir = dir
        @actual = SitemapGolden.outputs(File.join(dir, '_site'))
        golden_dir = File.join(SITEMAP_GOLDEN_DIR, name)
        @golden = %w[sitemap.xml robots.txt].to_h { |file| [file, File.read(File.join(golden_dir, file))] }
      end

      after(:all) { FileUtils.remove_entry(@dir) }

      it 'writes the same robots.txt' do
        expect(self.class.squish(@actual['robots.txt'])).to eq(self.class.squish(@golden['robots.txt']))
      end

      if site['files'].key?('sitemap.xml')
        it 'keeps the site’s own sitemap.xml' do
          expect(@actual['sitemap.xml']).to eq(@golden['sitemap.xml'])
        end
      else
        it 'lists the same URLs in the same order, with the same lastmod' do
          golden = self.class.entries(@golden['sitemap.xml'])
          SITEMAP_DEVIATIONS[name]&.then { |fix| self.class.instance_exec(golden, &fix) }
          expect(self.class.entries(@actual['sitemap.xml'])).to eq(golden)
        end
      end
    end
  end
end
