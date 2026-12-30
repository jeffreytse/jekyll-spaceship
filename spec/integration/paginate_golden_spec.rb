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
  def self.folder_links(golden)
    golden['pages'].each do |page|
      pager = page['paginator'] or next
      fix = ->(path) { path.is_a?(String) && path.end_with?('/index.html') ? path.delete_suffix('index.html') : path }
      pager['page_path'] = fix.call(pager['page_path'])
      Array(pager['page_trail']).each { |entry| entry['path'] = fix.call(entry['path']) }
    end
  end

  # jekyll-paginate-v2 #251: the first page of an untitled page got the
  # site title as its page title
  def self.untitled_first_page(golden)
    first = golden['pages'].find { |page| page.dig('paginator', 'page') == 1 }
    first['output'] = first['output'].sub("<title>#{first['title']}</title>", '<title></title>')
    first['title'] = nil
  end

  # jekyll-paginate-v2 #230: without sort_reverse, newest first
  def self.newest_first(golden)
    pages = golden['pages'].select { |page| page['paginator'] }
    posts = pages.flat_map { |page| page['paginator']['posts'] }.reverse
    pages.each do |page|
      page['paginator']['posts'] = posts.shift(page['paginator']['per_page'])
      page.delete('output') # lists the posts
    end
  end

  DEVIATIONS = {
    'v2-basic' => %i[folder_links untitled_first_page],
    'v2-options' => %i[folder_links],
    'v2-collection' => %i[folder_links],
    'v2-permalink-default-sort' => %i[folder_links newest_first]
  }.freeze

  PaginateGolden.sites.each do |name, site|
    context "#{name} (#{site['plugin']})" do
      before(:all) do
        config = PaginateGolden.config(site).merge('jekyll-spaceship' => { 'processors' => ['paginate-processor'] })
        @built = PaginateGolden.sorted_entries do
          build_site(PaginateGolden.files(site).merge('_layouts/default.html' => ''), config: config)
        end
        @actual = PaginateGolden.dump(@built.site)
        @golden = JSON.parse(File.read(File.join(GOLDEN_DIR, "#{name}.json")))
        Array(DEVIATIONS[name]).each { |fix| self.class.send(fix, @golden) }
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

      if site['plugin'] == 'jekyll-paginate'
        it "gives only jekyll-paginate's fields" do
          pagers = @actual['pages'].filter_map { |p| p['paginator'] }
          expect(pagers.map(&:keys).uniq).to eq([Jekyll::Spaceship::Paginate::Pager::V1_FIELDS])
        end
      end

    end
  end
end
