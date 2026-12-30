# frozen_string_literal: true

require_relative '../fixtures/paginate/sites'

# The vendored theme templates (spec/fixtures/paginate/themes) on a site
# paginated with the new `paginate:` config: every link they render leads
# to the page it names.
RSpec.describe 'theme templates with the paginate: config' do
  include SiteHelpers

  THEME_LAYOUT = PaginateGolden::LIST_LAYOUT.sub(
    '{{ content }}',
    %(<nav id="mm2">{% include paginator-v2.html %}</nav>\n<i id="size">{{ site.paginate | plus: 0 }}</i>\n{{ content }})
  )

  THEME_URLS = { 1 => '/', 2 => '/page/2/', 3 => '/page/3/', 4 => '/page/4/' }.freeze

  def self.site_files(front)
    themes = Dir.glob('_includes/*', base: PaginateGolden::THEMES)
                .to_h { |f| [f, File.read(File.join(PaginateGolden::THEMES, f))] }
    { '_layouts/list.html' => THEME_LAYOUT, 'index.html' => "---\nlayout: list\n#{front}---\n",
      'all.html' => "---\n---\n<div id=\"minima\">{% include minima-home-posts.html %}</div>\n" }
      .merge(PaginateGolden::POSTS).merge(themes)
  end

  THEME_VARIANTS = {
    'site defaults in _config.yml' => [
      "paginate: posts\n", { 'jekyll-spaceship' => { 'paginate-processor' => { 'defaults' => { 'per_page' => 2 } } } }
    ],
    'front matter only' => ["paginate:\n  per_page: 2\n", {}]
  }.freeze

  def normalize(href)
    href.delete_prefix('https://example.com').delete_prefix('/sub')
  end

  # [text, link] of a template's links to pages
  def links(page, id)
    selector = id == 'minima' ? '#minima .pager a' : "##{id} a"
    @built.html(page).css(selector).map { |a| [a.text.strip, a['href']] }.reject { |_, href| href == '#' }
  end

  THEME_VARIANTS.each do |variant, (front, config)|
    context variant do
      before(:all) do
        @built = build_site(self.class.site_files(front),
                            config: { 'url' => 'https://example.com', 'baseurl' => '/sub', 'permalink' => 'pretty' }.merge(config))
      end

      after(:all) { @built.cleanup }

      it 'makes four pages of two posts' do
        pages = @built.site.pages.select(&:pager).sort_by { |p| p.pager.page }
        expect(pages.map(&:url)).to eq(THEME_URLS.values)
      end

      {
        'mm' => 'Minimal Mistakes (paginator.html, with paginator-v1.html)',
        'mm2' => 'Minimal Mistakes (paginator-v2.html)',
        'chirpy' => 'Chirpy',
        'bj' => 'Beautiful Jekyll',
        'minima' => 'minima'
      }.each do |id, theme|
        it "renders #{theme} with links to the pages they name" do
          links = links('page/2/index.html', id)
          hrefs = links.map { |_, href| normalize(href) }
          expect(hrefs).to include(THEME_URLS[1], THEME_URLS[3])
          expect(hrefs - THEME_URLS.values).to eq([])
          links.each do |text, href|
            expect(normalize(href)).to eq(THEME_URLS[text.to_i]) if text.match?(/\A\d+\z/)
          end
        end
      end

      def numbers(id)
        @built.html('page/2/index.html').css("##{id} li").map(&:text).map(&:strip).grep(/\A\d+\z/)
      end

      it 'numbers every page in the Minimal Mistakes and Chirpy navigation' do
        %w[mm chirpy].each { |id| expect(numbers(id)).to eq(%w[1 2 3 4]), id }
      end

      it 'numbers only the first and last page in paginator-v2.html: page_trail is nil, as jekyll-paginate-v2 without trail:' do
        expect(numbers('mm2')).to eq(%w[1 4])
      end

      it 'gives themes the page size as site.paginate, a number' do
        expect(@built.html('page/2/index.html').at('#size').text).to eq('2')
      end

      it "lists minima's posts of the page" do
        expect(@built.html('page/2/index.html').css('#minima .post-link').size).to eq(2)
      end

      it "lists site.posts with minima's home on a page that is not paginated" do
        expect(@built.html('all/index.html').css('#minima .post-link').size).to eq(@built.site.posts.docs.size)
      end

      it 'leaves the site config as it was, also after a failed render' do
        page = @built.site.pages.find(&:pager)
        Jekyll::Spaceship::Paginate::Themes.enter(page)
        Jekyll::Spaceship::Paginate::Themes.restore(@built.site)
        expect(@built.site.config['paginate_path']).to eq('/page:num')
        expect(@built.site.config['paginate']).to eq(config['paginate'])
      end

      it 'puts the site config back when the next build starts, after a failed render' do
        page = @built.site.pages.find(&:pager)
        Jekyll::Spaceship::Paginate::Themes.enter(page)
        Jekyll::Hooks.trigger(:site, :after_reset, @built.site)
        expect(@built.site.config['paginate_path']).to eq('/page:num')
        expect(@built.site.config['paginate']).to eq(config['paginate'])
      end
    end
  end
end
