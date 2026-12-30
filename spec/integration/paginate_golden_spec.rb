# frozen_string_literal: true

require 'json'
require_relative '../fixtures/paginate/sites'

# Switching from jekyll-paginate or jekyll-paginate-v2 is removing the gem:
# for the same site and config, jekyll-spaceship writes the same files, the
# same pages (url, name, dir, path, title, order in site.pages), the same
# `paginator` values and the same theme navigation (Minimal Mistakes,
# Chirpy, Beautiful Jekyll, minima) as what the real plugins produced,
# recorded in spec/fixtures/paginate/golden by generate.rb.
#
# Only the deviations listed in the README's migration section differ, and
# are applied to the recorded values below.
RSpec.describe 'pagination compatibility (golden)' do
  include SiteHelpers

  GOLDEN_DIR = File.expand_path("../fixtures/paginate/golden/jekyll-#{Jekyll::VERSION.split('.').first}", __dir__)

  # jekyll-paginate-v2 #98, #106, #263: page_path and trail paths ended
  # with index.html, unlike the other paths; the folder serves the same file
  # (and a generated page's permalink is its page_path)
  def self.folder_links(golden, _site)
    golden['pages'].each do |page|
      pager = page['paginator'] or next
      fix = ->(path) { path.is_a?(String) && path.end_with?('/index.html') ? path.delete_suffix('index.html') : path }
      pager['page_path'] = fix.call(pager['page_path'])
      Array(pager['page_trail']).each { |entry| entry['path'] = fix.call(entry['path']) }
      data = page['data']
      data['permalink'] = fix.call(data['permalink']) if data
    end
  end

  # jekyll-paginate-v2 #251: the first page of an untitled page got the
  # site title as its page title
  def self.untitled_first_page(golden, _site)
    first = golden['pages'].find { |page| page.dig('paginator', 'page') == 1 }
    first['output'] = first['output'].sub("<title>#{first['title']}</title>", '<title></title>')
    first['title'] = nil
  end

  # jekyll-paginate-v2 #230: without sort_reverse, newest first
  def self.newest_first(golden, _site)
    pages = golden['pages'].select { |page| page['paginator'] }
    posts = pages.flat_map { |page| page['paginator']['posts'] }.reverse
    pages.each do |page|
      page['paginator']['posts'] = posts.shift(page['paginator']['per_page'])
      page.delete('output') # lists the posts
    end
  end

  # --- autopages ---------------------------------------------------------
  #
  # Proposed deviations from jekyll-paginate-v2's autopages, for the
  # translator (#192) to confirm or drop. Generated file paths stay the
  # same, except for pages that are dropped.

  def self.autopages(golden)
    golden['pages'].select { |page| page.dig('data', 'autopage') }
  end

  def self.drop_pages(golden, pages)
    golden['pages'] -= pages
    golden['files'] -= pages.map { |page| page['url'].delete_prefix('/') }
  end

  # jekyll-paginate-v2 #236: a tag or category only hidden items have got an
  # empty page; no page is made for an empty list
  def self.no_empty_pages(golden, _site)
    drop_pages(golden, autopages(golden).select { |page| page.dig('paginator', 'total_posts').zero? })
  end

  # jekyll-paginate-v2 #83: tags, categories and collections not in the
  # config got pages even without their layout, so a site using only one
  # kind had to turn the others off; no pages are made without the layout
  def self.missing_layouts(golden, site)
    missing = autopages(golden).reject do |page|
      site['files'].key?("_layouts/#{page.dig('data', 'layout')}.html")
    end
    drop_pages(golden, missing)
  end

  # jekyll-paginate-v2 #225: the title pattern got the lower-cased (and
  # slugified) name; it gets the name as written, its display name
  def self.display_name_titles(golden, site)
    titles = {}
    autopages(golden).each do |page|
      data = page['data']
      kind, key = data['pagination'].find { |k, _| k != 'collection' } || ['collection', data['pagination']['collection']]
      kinds = { 'tag' => 'tags', 'category' => 'categories', 'collection' => 'collections' }
      slugify = site['config']['autopages'].dig(kinds[kind], 'slugify') || {}
      slug = Jekyll::Utils.slugify(key, mode: slugify['mode'] || 'none', cased: slugify['cased'])
      title = page['title'].sub(slug, data['autopage']['display_name'])
      titles[page['title']] = title
      page['output'] = page['output'].sub("<title>#{page['title']}</title>", "<title>#{title}</title>")
      page['title'] = title
    end
    golden['pages'].each do |page|
      Array(page.dig('paginator', 'page_trail')).each { |entry| entry['title'] = titles.fetch(entry['title'], entry['title']) }
    end
  end

  # jekyll-paginate-v2 #20, #171, #174: names went into URLs unescaped
  # (`/tag/c#/` links to `/tag/c`); they are escaped as Jekyll escapes
  # URLs, and lead to the same files
  def self.escaped_urls(golden, _site)
    escape = ->(path) { path.is_a?(String) ? Jekyll::URL.escape_path(path) : path }
    autopages(golden).each do |page|
      old = page['dir']
      %w[url dir].each { |key| page[key] = escape.call(page[key]) }
      page['data']['permalink'] = escape.call(page['data']['permalink'])
      page['output'] = page['output'].gsub(old, page['dir']) if page['output'] && old != page['dir']
      pager = page['paginator']
      pager.each_key { |key| pager[key] = escape.call(pager[key]) if key.end_with?('_path') }
      Array(pager['page_trail']).each { |entry| entry['path'] = escape.call(entry['path']) }
    end
  end

  # No jekyll-paginate-v2 issue: the last_page_path of a list with one page
  # was a later page's path (/tag/go/page1/), a file that is not written;
  # it is the first page's
  def self.one_page_last_path(golden, _site)
    golden['pages'].each do |page|
      pager = page['paginator']
      next unless pager && pager['total_pages'] == 1

      old = pager['last_page_path']
      pager['last_page_path'] = pager['first_page_path']
      page['output'] = page['output'].gsub(old, pager['first_page_path']) if page['output']
    end
  end

  AUTOPAGES = %i[
    no_empty_pages missing_layouts display_name_titles escaped_urls folder_links one_page_last_path
  ].freeze

  DEVIATIONS = {
    'v2-basic' => %i[folder_links untitled_first_page],
    'v2-options' => %i[folder_links],
    'v2-collection' => %i[folder_links],
    'v2-permalink-default-sort' => %i[folder_links newest_first],
    'autopages-v2-example' => AUTOPAGES,
    'autopages-categories' => AUTOPAGES
  }.freeze

  # The autopages fixtures are recorded; jekyll-spaceship doesn't make
  # autopages yet. The deviations above say what it is expected to change.
  PENDING = 'autopages translator not implemented yet (#192)'

  PaginateGolden.sites.each do |name, site|
    pending = site['config'].key?('autopages') ? { skip: PENDING } : {}
    context "#{name} (#{site['plugin']})", **pending do
      before(:all) do
        config = PaginateGolden.config(site).merge('jekyll-spaceship' => { 'processors' => ['paginate-processor'] })
        @built = PaginateGolden.sorted_entries do
          build_site({ '_layouts/default.html' => '' }.merge(PaginateGolden.files(site)), config: config)
        end
        @actual = PaginateGolden.dump(@built.site)
        @golden = JSON.parse(File.read(File.join(GOLDEN_DIR, "#{name}.json")))
        Array(DEVIATIONS[name]).each { |fix| self.class.send(fix, @golden, site) }
      end

      after(:all) { @built.cleanup }

      it 'writes the same files' do
        expect(@actual['files']).to eq(@golden['files'])
      end

      it 'has the same pages in site.pages, in the same order' do
        keys = %w[url name dir path title]
        expect(@actual['pages'].map { |p| p.slice(*keys) }).to eq(@golden['pages'].map { |p| p.slice(*keys) })
      end

      it 'gives every page the same paginator values, of the same types, in the same order' do
        golden = @golden['pages'].map { |p| p['paginator'] }
        actual = @actual['pages'].map { |p| p['paginator'] }
        expect(actual.map { |p| p&.to_a }).to eq(golden.map { |p| p&.to_a })
      end

      it 'renders the same theme navigation' do
        rendered = @golden['pages'].each_index.select { |i| @golden['pages'][i].key?('output') }
        expect(rendered.map { |i| @actual['pages'][i]&.dig('output') })
          .to eq(rendered.map { |i| @golden['pages'][i]['output'] })
      end

      if site['plugin'] == 'jekyll-paginate-v2'
        it 'gives every page the same page data (autogen, pagination_info, autopages)' do
          expect(@actual['pages'].map { |p| p['data'] }).to eq(@golden['pages'].map { |p| p['data'] })
        end
      end

      if site['plugin'] == 'jekyll-paginate'
        it "gives only jekyll-paginate's fields" do
          pagers = @actual['pages'].filter_map { |p| p['paginator'] }
          expect(pagers.map(&:keys).uniq).to eq([Jekyll::Spaceship::Paginate::Pager::V1_FIELDS])
        end
      end

    end
  end
end
