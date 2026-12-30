# frozen_string_literal: true

require 'cgi'
require 'json'
require 'time'
require 'nokogiri'
require_relative '../fixtures/seo/sites'
require_relative '../fixtures/paginate/sites'

# Switching from jekyll-seo-tag is removing the gem: for the same site,
# jekyll-spaceship's {% seo %} writes the same <title>, <meta> and <link>
# elements and the same JSON-LD (as data) as what jekyll-seo-tag wrote,
# recorded in spec/fixtures/seo/golden by generate.rb, and a theme without
# {% seo %} gets the same tags in its <head>. Dates are compared as times
# (the time zone they are written in is the machine's).
#
# The deviations below are applied to the recorded tags; each one fixes
# something jekyll-seo-tag got wrong (README: "SEO").
RSpec.describe 'SEO compatibility with jekyll-seo-tag (golden)' do
  include SiteHelpers

  SEO_GOLDEN_DIR = File.expand_path("../fixtures/seo/golden/jekyll-#{Jekyll::VERSION.split('.').first}", __dir__)
  SEO_DATES = %w[article:published_time article:modified_time].freeze

  # The SEO elements of a page's <head>: [kind, attributes] of each
  # <title>, <meta> and <link>, and the JSON-LD as data, sorted
  def self.elements(html)
    head = Nokogiri::HTML5(html).at('head')
    head.element_children.filter_map do |node|
      case node.name
      when 'title' then ['title', node.text]
      when 'meta', 'link'
        attributes = node.attribute_nodes.to_h { |a| [a.name, a.value] }
        attributes['content'] = utc(attributes['content']) if SEO_DATES.include?(attributes['property'])
        [node.name, attributes.sort.to_h]
      when 'script'
        ['json-ld', json(JSON.parse(node.text))] if node['type'] == 'application/ld+json'
      end
    end.sort_by(&:inspect)
  end

  # The kinds and keys of the elements of a <head>, in order
  def self.order(html)
    Nokogiri::HTML5(html).at('head').element_children.map do |node|
      [node.name, node['name'] || node['property'] || node['rel'] || node['type']]
    end
  end

  # What differs, the JSON-LD key by key
  def self.difference(golden, actual)
    lines = []
    old_ld = golden.find { |kind, _| kind == 'json-ld' }&.last || {}
    new_ld = actual.find { |kind, _| kind == 'json-ld' }&.last || {}
    (old_ld.keys | new_ld.keys).each do |key|
      lines << "  json-ld #{key}: #{old_ld[key].inspect} => #{new_ld[key].inspect}" if old_ld[key] != new_ld[key]
    end
    others = ->(list) { list.reject { |kind, _| kind == 'json-ld' } }
    (others.call(golden) - others.call(actual)).each { |element| lines << "  - #{element.inspect}" }
    (others.call(actual) - others.call(golden)).each { |element| lines << "  + #{element.inspect}" }
    lines.join("\n")
  end

  def self.json(data)
    %w[datePublished dateModified].each { |key| data[key] = utc(data[key]) if data[key] }
    data
  end

  def self.utc(time)
    Time.iso8601(time).utc.iso8601
  end

  def self.golden(name)
    dir = File.join(SEO_GOLDEN_DIR, name)
    Dir.glob('**/*.html', base: dir).sort.to_h { |path| [path, elements(File.read(File.join(dir, path)))] }
  end

  def self.build(name, site, inject:)
    files = site['files']
    files = files.transform_values { |content| content.gsub(/\{% seo[^%]*%\}/, '') } if inject
    config = SeoGolden.config(site).merge(
      'jekyll-spaceship' => { 'processors' => %w[seo-processor paginate-processor] }
    )
    dir = Dir.mktmpdir("seo-golden-#{name}")
    SeoGolden.write(site, dir, files)
    yield dir, config
  end

  # Helpers of the deviations: page, the elements of a recorded page
  def self.ld(page)
    page.find { |kind, _| kind == 'json-ld' }.last
  end

  def self.find(page, attributes)
    page.find { |kind, attrs| kind != 'json-ld' && attributes <= attrs } ||
      raise("#{attributes} is not in the recorded page")
  end

  def self.drop(page, *attributes)
    attributes.each { |attrs| page.delete(find(page, attrs)) }
  end

  def self.replace(page, attributes, changes)
    element = find(page, attributes)
    element[1] = element[1].merge(changes).sort.to_h
  end

  def self.add(page, kind, attributes)
    page << [kind, attributes.sort.to_h]
  end

  # A deviation must change something, or it is stale
  def self.change(page, key, from, to)
    data = ld(page)
    raise "JSON-LD #{key} is #{data[key].inspect}, not #{from.inspect}" unless data[key] == from

    to.nil? ? data.delete(key) : data[key] = to
  end

  # Not an article: a page with a date, or a document of a collection
  def self.not_article(page)
    change(page, '@type', 'BlogPosting', 'WebPage')
    change(page, 'mainEntityOfPage', ld(page)['mainEntityOfPage'], nil)
    replace(page, { 'property' => 'og:type' }, 'content' => 'website')
    drop(page, { 'property' => 'article:published_time' })
    drop(page, { 'property' => 'article:modified_time' }) if page.any? { |_, a| a['property'] == 'article:modified_time' }
  end

  def self.described(page, text)
    replace(page, { 'name' => 'description' }, 'content' => text)
    replace(page, { 'property' => 'og:description' }, 'content' => text)
    ld(page)['description'] = text
  end

  SEO_DEVIATIONS = {
    'complete' => lambda do |pages|
      pages.each_value do |page|
        # JSON-LD is data, not HTML: its text is plain, without entities
        %w[description headline name].each { |key| ld(page)[key] &&= CGI.unescapeHTML(ld(page)[key]) }
        # the publisher is the site (social name or title), not the author
        # of the page: a guest post is not published by its guest
        ld(page)['publisher']['name'] = 'Spaceship Org'
      end
      # schema.org types are case sensitive: ImageObject, not imageObject
      change(pages['2024/01/05/html-title.html'], 'image',
             ld(pages['2024/01/05/html-title.html'])['image'],
             ld(pages['2024/01/05/html-title.html'])['image'].merge('@type' => 'ImageObject'))
      # a Twitter handle has no space: the author's name is not one
      %w[2024/01/05/html-title.html 2024/01/15/excerpt.html 2024/01/20/plain.html].each do |path|
        drop(pages[path], { 'name' => 'twitter:creator', 'content' => '@Carl Coder' })
      end
      # every article type is the main entity of its page, not only
      # BlogPosting (`seo: type: NewsArticle`)
      seo_map = pages['2024/01/10/seo-map.html']
      change(seo_map, 'mainEntityOfPage', nil, { '@type' => 'WebPage', '@id' => ld(seo_map)['url'] })
      # the about page is a page of the site, not the site (WebSite)
      change(pages['about/index.html'], '@type', 'WebSite', 'WebPage')
      # a page with a date, or a document, is not an article
      %w[dated-page.html docs/dated.html].each { |path| not_article(pages[path]) }
      guide = pages['docs/guide.html']
      if ld(guide)['@type'] == 'BlogPosting'
        not_article(guide)
        # Jekyll 4 dates an undated document at the build time
        change(guide, 'datePublished', ld(guide)['datePublished'], nil)
        change(guide, 'dateModified', ld(guide)['dateModified'], nil)
      end
      # a page without a description: its first paragraph, not the site's
      # description on every page
      described(pages['about/index.html'], 'We build ships.')
      described(pages['undescribed.html'], 'The first words of this page.')
      # a page without an image: its first image, for link previews
      undescribed = pages['undescribed.html']
      add(undescribed, 'meta', 'property' => 'og:image', 'content' => 'https://example.com/img/pic.png')
      add(undescribed, 'meta', 'name' => 'twitter:image', 'content' => 'https://example.com/img/pic.png')
      ld(undescribed)['image'] = 'https://example.com/img/pic.png'
    end,
    'baseurl' => lambda do |pages|
      # a home page without a description, on a site without one: its
      # first paragraph
      home = pages['index.html']
      add(home, 'meta', 'name' => 'description', 'content' => 'Body.')
      add(home, 'meta', 'name' => 'twitter:description', 'property' => 'og:description', 'content' => 'Body.')
      ld(home)['description'] = 'Body.'
    end
  }.freeze

  def self.deviate(name, pages)
    pages = Marshal.load(Marshal.dump(pages))
    SEO_DEVIATIONS[name]&.then { |fix| instance_exec(pages, &fix) }
    pages.transform_values { |page| page.sort_by(&:inspect) }
  end

  SeoGolden.sites.each do |name, site|
    context name do
      before(:all) do
        @saved_tag = SeoHelpers.use_spaceship_tag
        @golden = self.class.deviate(name, self.class.golden(name))
        @actual = {}
        [false, true].each do |inject|
          self.class.build(name, site, inject: inject) do |dir, config|
            reset_spaceship_processors
            Jekyll::Spaceship::Config.class_variable_set(:@@store, {})
            built = new_site(dir, config)
            PaginateGolden.sorted_entries { built.process }
            outputs = SeoGolden.outputs(File.join(dir, '_site'))
            @order = outputs.transform_values { |h| self.class.order(h) } unless inject
            @actual[inject] = outputs.transform_values { |h| self.class.elements(h) }
          ensure
            FileUtils.remove_entry(dir)
          end
        end
      end

      after(:all) { SeoHelpers.restore_tag(@saved_tag) }

      if name == 'minimal'
        it 'writes the tags in the same order' do
          dir = File.join(SEO_GOLDEN_DIR, name)
          @order.each { |path, order| expect(order).to eq(self.class.order(File.read(File.join(dir, path)))), path }
        end
      end

      it 'writes the same pages' do
        expect(@actual[false].keys.sort).to eq(@golden.keys.sort)
      end

      { '{% seo %}' => false, 'a theme without {% seo %}' => true }.each do |label, inject|
        it "writes the same tags with #{label}" do
          diffs = @golden.filter_map do |path, golden|
            actual = @actual[inject][path]
            next if actual == golden

            "#{path}:\n#{self.class.difference(golden, actual.to_a)}"
          end
          expect(diffs).to be_empty, diffs.join("\n")
        end
      end
    end
  end
end
