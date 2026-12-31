# frozen_string_literal: true

# #159: sizes of local images and lazy loading in a real site build
RSpec.describe 'image sizes and lazy loading (image-processor)' do
  include SiteHelpers

  def config(cache: false)
    {
      'baseurl' => '/blog',
      'url' => 'https://example.com',
      'jekyll-spaceship' => {
        'cache' => cache,
        'processors' => %w[emoji-processor image-processor],
        'emoji-processor' => { 'format' => 'image' }
      }
    }
  end

  def files
    {
      'assets/hero.png' => png_bytes(64, 32),
      'assets/photo.jpg' => jpeg_bytes(800, 600),
      'docs/chart.svg' => svg_bytes('viewBox="0 0 200 100"'),
      'docs/page.md' => <<~TEXT
        ---
        layout: default
        ---
        ![hero]({{ site.baseurl }}/assets/hero.png) :smile:

        ![photo](../assets/photo.jpg)

        <img src="chart.svg" width="50" alt="chart">

        ![remote](https://cdn.example.org/a.png)

            <img src="../assets/photo.jpg">
      TEXT
    }
  end

  before do
    allow(Jekyll::Cache).to receive(:clear_if_config_changed) if defined?(Jekyll::Cache)
  end

  after { @built&.cleanup }
  after(:all) { Jekyll::Spaceship::Manager.class_variable_set(:@@_processors, []) }

  def images
    @built.html('docs/page.html').css('body img').reject { |img| img['class'] == 'emoji' }
  end

  it 'sets the sizes of local images and lazy-loads all but the first image' do
    @built = build_site(files, config: config)

    hero, photo, chart, remote = images
    expect(hero.to_h.values_at('width', 'height', 'loading')).to eq(['64', '32', nil])
    expect(photo.to_h.values_at('width', 'height', 'loading', 'decoding')).to eq(%w[800 600 lazy async])
    expect(chart.to_h.values_at('width', 'height')).to eq(%w[50 25])
    expect(remote.to_h.values_at('width', 'loading')).to eq([nil, 'lazy'])
    # as the emoji processor made it
    expect(@built.html('docs/page.html').at('img.emoji').to_h.values_at('width', 'height', 'loading'))
      .to eq(%w[20 20 lazy])
    expect(@built.output('docs/page.html')).to include('&lt;img src="../assets/photo.jpg"&gt;')
  end

  it 'updates the sizes of a cached page when an image changes' do
    @built = build_site(files, config: config(cache: true))
    expect(images.first['width']).to eq('64')

    File.binwrite(File.join(@built.dir, 'assets/hero.png'), png_bytes(10, 5))
    @built.site.process

    expect(images.first.to_h.values_at('width', 'height')).to eq(%w[10 5])
  end

  it 're-renders a page whose image changed in an incremental build' do
    @built = build_site(files, config: config.merge('incremental' => true))
    expect(images.first['width']).to eq('64')

    hero = File.join(@built.dir, 'assets/hero.png')
    File.binwrite(hero, png_bytes(10, 5))
    File.utime(Time.now + 5, Time.now + 5, hero)
    site = new_site(@built.dir, config.merge('incremental' => true))
    site.process

    expect(images.first.to_h.values_at('width', 'height')).to eq(%w[10 5])
  end

  it 'sizes only files the site publishes, matched by their url' do
    site = {
      'exclude' => ['private'],
      'collections' => { 'gallery' => { 'output' => true } }
    }
    @built = build_site({
      'assets/My Photo.png' => png_bytes(12, 6),
      '_gallery/cat.png' => png_bytes(30, 20),
      '_drafts_img/raw.png' => png_bytes(7, 7),
      'private/secret.png' => png_bytes(8, 8),
      'assets/Case.png' => png_bytes(9, 3),
      'docs/page.md' => <<~TEXT
        ---
        layout: default
        ---
        <img src="/blog/assets/My%20Photo.png">
        <img src="/blog/gallery/cat.png">
        <img src="/blog/_drafts_img/raw.png">
        <img src="/blog/private/secret.png">
        <img src="/blog/ASSETS/CASE.PNG">
        <img src="/blog/assets/Case.png">
      TEXT
    }, config: config.merge(site))

    widths = @built.html('docs/page.html').css('body img').map { |img| img['width'] }
    expect(widths).to eq(['12', '30', nil, nil, nil, '9'])
  end

  def facade_site(loading)
    media = config
    media['jekyll-spaceship']['processors'] = %w[media-processor image-processor]
    media['jekyll-spaceship']['media-processor'] = { 'facade' => true, 'loading' => loading }
    @built = build_site({
      'assets/hero.png' => png_bytes(64, 32),
      'index.md' => <<~TEXT
        ---
        layout: default
        ---
        ![video](https://www.youtube.com/watch?v=dQw4w9WgXcQ)

        ![hero]({{ site.baseurl }}/assets/hero.png)

        ![hero]({{ site.baseurl }}/assets/hero.png)
      TEXT
    }, config: media)
    @built.html('index.html').css('body img')
  end

  it "leaves the thumbnail of a media facade to the media processor's eager loading" do
    thumbnail, first, second = facade_site('eager')
    expect(thumbnail['src']).to include('ytimg.com')
    expect(thumbnail.to_h.values_at('loading', 'decoding')).to eq([nil, nil])
    expect(first.to_h.values_at('width', 'loading')).to eq(['64', nil])
    expect(second['loading']).to eq('lazy')
  end

  it "leaves the thumbnail of a media facade to the media processor's lazy loading" do
    thumbnail, first, second = facade_site('lazy')
    expect(thumbnail.to_h.values_at('loading', 'decoding', 'width')).to eq(['lazy', nil, nil])
    expect(first.to_h.values_at('width', 'loading')).to eq(['64', nil])
    expect(second['loading']).to eq('lazy')
  end

  it 'keeps the sizes and lazy loading of images in feed entries' do
    feed = config
    feed['jekyll-spaceship']['processors'] = %w[feed-processor image-processor]
    @built = build_site({
      'assets/hero.png' => png_bytes(64, 32),
      'assets/photo.jpg' => jpeg_bytes(800, 600),
      '_posts/2024-01-01-post.md' => <<~TEXT
        ---
        title: Post
        layout: default
        ---
        ![hero]({{ site.baseurl }}/assets/hero.png)

        ![photo]({{ site.baseurl }}/assets/photo.jpg)
      TEXT
    }, config: feed)

    doc = Nokogiri::XML(@built.output('feed.xml'))
    doc.remove_namespaces!
    hero, photo = Nokogiri::HTML5.fragment(doc.at('//entry/content').text).css('img')
    expect(hero.to_h.values_at('width', 'height', 'loading')).to eq(['64', '32', nil])
    expect(photo.to_h.values_at('width', 'height', 'loading', 'decoding')).to eq(%w[800 600 lazy async])
  end
end
