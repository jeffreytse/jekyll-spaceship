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
end
