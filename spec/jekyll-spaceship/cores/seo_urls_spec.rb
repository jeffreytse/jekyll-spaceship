# frozen_string_literal: true

RSpec.describe Jekyll::Spaceship::Seo::Urls do
  def site(config = {})
    Jekyll::Site.new(Jekyll.configuration({ 'quiet' => true }.merge(config)))
  end

  def urls(config = {}, drop_html: false)
    described_class.new(site(config), drop_html: drop_html)
  end

  describe '#absolute' do
    it 'is what Jekyll’s absolute_url gives' do
      expect(urls({ 'url' => 'https://example.com', 'baseurl' => '/blog' }).absolute('/a b/')).to eq('https://example.com/blog/a%20b/')
    end

    it 'has no double slash when the url ends in /' do
      expect(urls({ 'url' => 'https://example.com/' }).absolute('/about/')).to eq('https://example.com/about/')
      expect(urls({ 'url' => 'https://example.com/', 'baseurl' => '/blog/' }).absolute('/')).to eq('https://example.com/blog/')
    end

    it 'is root-relative without a url, with the baseurl' do
      expect(urls({ 'baseurl' => '/blog' }).absolute('/about/')).to eq('/blog/about/')
      expect(urls({ 'url' => '' }).absolute('about/')).to eq('/about/')
    end

    it 'keeps an absolute URL' do
      expect(urls({ 'url' => 'https://example.com' }).absolute('https://cdn.example.com/x.png')).to eq('https://cdn.example.com/x.png')
    end

    it 'is nil for nil' do
      expect(urls.absolute(nil)).to be_nil
    end
  end

  describe '#page_path' do
    it 'drops a trailing index.html' do
      expect(urls.page_path('/docs/index.html')).to eq('/docs/')
      expect(urls.page_path('/index.html')).to eq('/')
      expect(urls.page_path('/index.html/x.html')).to eq('/index.html/x.html')
    end

    it 'drops .html with drop_html' do
      expect(urls(drop_html: true).page_path('/about.html')).to eq('/about')
      expect(urls(drop_html: true).page_path('/docs/index.html')).to eq('/docs/')
      expect(urls(drop_html: true).page_path('/feed.xml')).to eq('/feed.xml')
      expect(urls.page_path('/about.html')).to eq('/about.html')
    end
  end

  describe '#canonical' do
    it 'is the absolute URL of the page path' do
      expect(urls({ 'url' => 'https://example.com/' }, drop_html: true).canonical('/a/b.html')).to eq('https://example.com/a/b')
    end
  end

  describe '.for' do
    it 'drops .html when seo-processor asks to' do
      Jekyll::Spaceship::Config.load('jekyll-spaceship' => {
                                       'processors' => ['seo-processor'],
                                       'seo-processor' => { 'canonical' => { 'drop_html' => true } }
                                     })
      expect(described_class.for(site('url' => 'https://example.com')).canonical('/a.html')).to eq('https://example.com/a')
    ensure
      Jekyll::Spaceship::Manager.class_variable_set(:@@_processors, [])
      Jekyll::Spaceship::Config.class_variable_set(:@@store, {})
      Jekyll::Spaceship::Seo.builds.clear
    end

    it 'keeps .html without seo-processor' do
      Jekyll::Spaceship::Manager.class_variable_set(:@@_processors, [])
      expect(described_class.for(site('url' => 'https://example.com')).canonical('/a.html')).to eq('https://example.com/a.html')
    end
  end
end
