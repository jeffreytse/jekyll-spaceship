# frozen_string_literal: true

RSpec.describe Jekyll::Spaceship::ArtworkProcessor do
  include SiteHelpers

  def seo_layout
    <<~HTML
    <!DOCTYPE html>
    <html><head><meta charset="utf-8">{% seo %}</head><body>{{ content }}</body></html>
    HTML
  end

  around do |example|
    saved = SeoHelpers.use_spaceship_tag
    example.run
  ensure
    SeoHelpers.restore_tag(saved)
  end

  # converted images of an earlier example's build
  before { Jekyll::Spaceship::Artwork::Renderer.memory.clear }
  after { @built&.cleanup }

  # SVG cards, so no converter is needed, unless options say otherwise
  def svg_card
    { 'artworks' => { 'card' => { 'format' => 'svg' } } }
  end

  # more: processors:, config: (of the site)
  def build(files, options = svg_card, more = {})
    spaceship = { 'processors' => more[:processors] || ['artwork-processor'], 'artwork-processor' => options }
    config = { 'title' => 'My blog', 'url' => 'https://example.com' }.merge(more[:config] || {})
                                                                    .merge('jekyll-spaceship' => spaceship)
    @built = build_site(files, config: config)
  end

  def post(title, front = {}, body = "Body.\n")
    front = { 'layout' => 'default', 'title' => title }.merge(front)
    "---\n#{front.map { |k, v| "#{k}: #{v}" }.join("\n")}\n---\n#{body}"
  end

  def doc(slug)
    @built.site.documents.find { |d| d.data['slug'] == slug || d.basename_without_ext.end_with?(slug) }
  end

  def artwork(slug)
    doc(slug).data['artwork']
  end

  def written(url)
    File.join(@built.dir, '_site', url)
  end

  def meta(path, key)
    node = @built.html(path).at("meta[name=\"#{key}\"], meta[property=\"#{key}\"]")
    node && node['content']
  end

  describe 'targets' do
    it 'gives each post the three built-in artworks, written to the site' do
      build('_posts/2024-01-01-a.md' => post('Hello'))
      art = artwork('a')
      expect(art.keys).to eq(%w[card background thumbnail])
      expect(art['card']).to include('width' => 1200, 'height' => 630, 'alt' => 'Hello – My blog', 'type' => 'image/svg+xml')
      expect(art['card']['url']).to match(%r{\A/assets/artwork/card/\h{16}\.svg\z})
      expect(art['background']).to include('width' => 1920, 'height' => 1080)
      expect(art['thumbnail']).to include('width' => 400, 'height' => 400)
      art.each_value { |a| expect(File).to exist(written(a['url'])) }
    end

    it 'gives layouts page.artwork' do
      build('_layouts/default.html' => '<img src="{{ page.artwork.thumbnail.url | relative_url }}">{{ content }}',
            '_posts/2024-01-01-a.md' => post('Hello'))
      expect(@built.output('2024/01/01/a.html')).to match(%r{<img src="/assets/artwork/thumbnail/\h{16}\.svg">})
    end

    it 'only targets the configured collections, overall or per artwork' do
      options = { 'collections' => %w[docs],
                  'artworks' => { 'card' => { 'format' => 'svg', 'collections' => %w[posts] } } }
      build({ '_posts/2024-01-01-a.md' => post('A'), '_docs/d.md' => post('D'), 'p.md' => post('P') },
            options, config: { 'collections' => { 'docs' => { 'output' => true } } })
      expect(artwork('a').keys).to eq(%w[card])
      expect(artwork('d').keys).to eq(%w[background thumbnail])
    end

    it 'skips a page with artwork: false' do
      build('_posts/2024-01-01-a.md' => post('A', 'artwork' => 'false'))
      expect(artwork('a')).to be(false)
    end

    it 'skips one artwork turned off in the front matter' do
      build('_posts/2024-01-01-a.md' => post('A', 'artwork' => '{ card: false }'))
      expect(artwork('a').keys).to eq(%w[background thumbnail])
    end

    it 'keeps a file of the page\'s own' do
      build('_posts/2024-01-01-a.md' => post('A', 'artwork' => '{ card: /img/mine.png }'))
      expect(artwork('a')['card']).to eq('url' => '/img/mine.png', 'type' => 'image/png', 'alt' => 'A – My blog', 'seo' => true)
      expect(Dir[File.join(@built.dir, '_site/assets/artwork/card/*')]).to be_empty
    end

    it 'skips the card, only, for a page with an image in its front matter or content' do
      build('_posts/2024-01-01-a.md' => post('A', 'image' => '/a.png'),
            '_posts/2024-01-02-b.md' => post('B', {}, "![x](/b.png)\n"),
            '_posts/2024-01-03-c.md' => post('C', {}, "<img src=\"/c.png\">\n"))
      %w[a b c].each { |slug| expect(artwork(slug).keys).to eq(%w[background thumbnail]) }
    end

    it 'turns a built-in off with false' do
      build({ '_posts/2024-01-01-a.md' => post('A') }, { 'artworks' => { 'card' => false, 'background' => false } })
      expect(artwork('a').keys).to eq(%w[thumbnail])
    end

    it 'shares one file between pages with the same artwork' do
      build('_posts/2024-01-01-a.md' => post('Same', 'date' => '2024-01-01'),
            '_posts/2024-01-02-b.md' => post('Same', 'date' => '2024-01-01'))
      expect(artwork('a')['background']['url']).to eq(artwork('b')['background']['url'])
    end
  end

  describe 'custom artworks' do
    it 'renders a Liquid template of the site' do
      options = { 'artworks' => { 'card' => false, 'background' => false, 'thumbnail' => false,
                                  'hero' => { 'template' => '_artwork/hero.svg', 'width' => 1600, 'height' => 500 } } }
      template = '<svg xmlns="http://www.w3.org/2000/svg" width="{{ width }}" height="{{ height }}">' \
                 '<text>{{ title }} {{ site.title }} {{ date | date: "%Y" }}</text></svg>'
      build({ '_artwork/hero.svg' => template, '_posts/2024-01-01-a.md' => post('A & B') }, options)
      hero = artwork('a')['hero']
      expect(hero).to include('width' => 1600, 'height' => 500, 'type' => 'image/svg+xml')
      expect(File.read(written(hero['url'])))
        .to eq('<svg xmlns="http://www.w3.org/2000/svg" width="1600" height="500"><text>A &amp; B My blog 2024</text></svg>')
    end

    it 'skips an artwork whose template is missing, with one warning' do
      options = { 'artworks' => { 'hero' => { 'template' => '_artwork/none.svg' }, 'card' => { 'format' => 'svg' } } }
      log = logged do
        build({ '_posts/2024-01-01-a.md' => post('A'), '_posts/2024-01-02-b.md' => post('B') }, options)
      end
      expect(log.scan('_artwork/none.svg').size).to eq(1)
      expect(artwork('a').keys).to eq(%w[card background thumbnail])
    end

    it 'warns once of a template failing on pages, and skips it there' do
      options = { 'artworks' => { 'hero' => { 'template' => '_artwork/inc.svg' }, 'card' => { 'format' => 'svg' } } }
      log = logged do
        build({ '_artwork/inc.svg' => '<svg>{% include none.svg %}</svg>', '_posts/2024-01-01-a.md' => post('A'),
                '_posts/2024-01-02-b.md' => post('B') }, options)
      end
      expect(log.scan('artworks.hero').size).to eq(1)
      expect(artwork('a')).not_to have_key('hero')
    end

    it 'warns of a template Liquid can\'t render and skips it' do
      options = { 'artworks' => { 'hero' => { 'template' => '_artwork/bad.svg' }, 'card' => { 'format' => 'svg' } } }
      log = logged { build({ '_artwork/bad.svg' => '<svg>{% if %}</svg>', '_posts/2024-01-01-a.md' => post('A') }, options) }
      expect(log).to include('_artwork/bad.svg')
      expect(artwork('a')).not_to have_key('hero')
    end
  end

  describe 'PNG' do
    def stub_converter(calls = [], result: :ok)
      allow(Jekyll::Spaceship::LocalDiagram).to receive(:capture) do |*command, stdin_data:, timeout:|
        calls << command
        raise Jekyll::Spaceship::LocalDiagram::CommandTimeout, "timed out after #{timeout} seconds" if result == :timeout

        File.binwrite(command[2], png_bytes(4, 2)) if result == :ok
        ['', result == :ok ? '' : 'bad svg', instance_double(Process::Status, success?: result == :ok)]
      end
      calls
    end

    let(:png) { { 'command' => ['/bin/sh', '{input}', '{output}', '{width}', '{height}'] } }

    it 'converts the card and makes it the og:image' do
      calls = stub_converter
      build({ '_layouts/default.html' => seo_layout, '_posts/2024-01-01-a.md' => post('Hello') }, png,
            processors: %w[artwork-processor seo-processor])
      card = artwork('a')['card']
      expect(card).to include('type' => 'image/png', 'seo' => true)
      expect(card['url']).to match(%r{\A/assets/artwork/card/\h{16}\.png\z})
      expect(File.binread(written(card['url']))).to eq(png_bytes(4, 2))
      expect(calls.size).to eq(1)
      expect(calls.first.last(2)).to eq(%w[1200 630])
      expect(meta('2024/01/01/a.html', 'og:image')).to eq("https://example.com#{card['url']}")
      expect(meta('2024/01/01/a.html', 'og:image:width')).to eq('1200')
      expect(meta('2024/01/01/a.html', 'og:image:height')).to eq('630')
      expect(meta('2024/01/01/a.html', 'og:image:alt')).to eq('Hello – My blog')
      expect(meta('2024/01/01/a.html', 'twitter:card')).to eq('summary_large_image')
    end

    it 'leaves the og:image of a page with an image alone' do
      stub_converter
      build({ '_layouts/default.html' => seo_layout, '_posts/2024-01-01-a.md' => post('A', 'image' => '/a.png') }, png,
            processors: %w[artwork-processor seo-processor])
      expect(meta('2024/01/01/a.html', 'og:image')).to eq('https://example.com/a.png')
    end

    it 'falls back to SVG without a converter, with one warning and no og:image' do
      log = logged do
        build({ '_layouts/default.html' => seo_layout, '_posts/2024-01-01-a.md' => post('A'),
                '_posts/2024-01-02-b.md' => post('B') },
              { 'command' => 'no-such-converter' }, processors: %w[artwork-processor seo-processor])
      end
      expect(log.scan('no converter').size).to eq(1)
      expect(log).to include('no-such-converter')
      expect(artwork('a')['card']).to include('type' => 'image/svg+xml')
      expect(artwork('a')['card']['url']).to end_with('.svg')
      expect(meta('2024/01/01/a.html', 'og:image')).to be_nil
    end

    it 'tries resvg, rsvg-convert and magick by default' do
      allow(Jekyll::Spaceship::Artwork::Renderer).to receive(:locate).and_return(nil)
      log = logged { build({ '_posts/2024-01-01-a.md' => post('A') }, {}) }
      expect(log).to include('resvg, rsvg-convert, magick')
    end

    it 'falls back to SVG when the converter fails or times out' do
      stub_converter(result: :timeout)
      log = logged { build({ '_posts/2024-01-01-a.md' => post('A') }, png) }
      expect(log).to include('timed out after 30 seconds')
      expect(artwork('a')['card']['type']).to eq('image/svg+xml')

      @built.cleanup
      stub_converter(result: :fail)
      log = logged { build({ '_posts/2024-01-01-a.md' => post('A') }, png) }
      expect(log).to include('bad svg')
      expect(artwork('a')['card']['type']).to eq('image/svg+xml')
    end

    it 'warns of a command whose arguments it doesn\'t know' do
      log = logged { build({ '_posts/2024-01-01-a.md' => post('A') }, { 'command' => '/bin/sh' }) }
      expect(log).to include('/bin/sh is not a converter known to its arguments')
      expect(artwork('a')['card']['type']).to eq('image/svg+xml')
    end

    it 'falls back to SVG when the converter can\'t be run' do
      allow(Jekyll::Spaceship::LocalDiagram).to receive(:capture).and_raise(Errno::EACCES, 'sh')
      log = logged { build({ '_posts/2024-01-01-a.md' => post('A') }, png) }
      expect(log).to include('sh failed: Permission denied')
      expect(artwork('a')['card']['type']).to eq('image/svg+xml')
    end

    it 'reuses converted images in the next build, until the title changes' do
      calls = stub_converter
      build({ '_posts/2024-01-01-a.md' => post('A') }, png)
      @built.site.process
      expect(calls.size).to eq(1)
      expect(File).to exist(written(artwork('a')['card']['url']))

      File.write(File.join(@built.dir, '_posts/2024-01-01-a.md'), post('Changed'))
      @built.site.process
      expect(calls.size).to eq(2)
    end
  end

  describe 'config' do
    def warnings(options)
      logged { build_processor(described_class, options) }
    end

    it 'warns of a bad size and uses the default' do
      processor = nil
      log = logged { processor = build_processor(described_class, 'artworks' => { 'card' => { 'width' => -5 } }) }
      expect(log).to include('artworks.card.width')
      expect(processor.config['artworks']['card']['width']).to eq(1200)
    end

    it 'warns of an unknown format' do
      expect(warnings('artworks' => { 'card' => { 'format' => 'gif' } })).to include('artworks.card.format')
    end

    it 'warns of an artwork that is not a mapping' do
      processor = nil
      log = logged { processor = build_processor(described_class, 'artworks' => { 'hero' => 'x.svg' }) }
      expect(log).to include('artworks.hero')
      expect(processor.config['artworks']).not_to have_key('hero')
    end

    it 'warns of a custom artwork without a template' do
      expect(warnings('artworks' => { 'hero' => { 'width' => 10 } })).to include('artworks.hero.template')
    end

    it 'warns of bad top-level settings' do
      log = warnings('timeout' => 0, 'collections' => 5, 'output_dir' => '', 'command' => 5, 'palette' => 'x')
      expect(log).to include('timeout', 'collections', 'output_dir', 'command', 'palette')
    end

    it 'warns of an unknown show item' do
      expect(warnings('artworks' => { 'card' => { 'show' => %w[site weather] } })).to include('artworks.card.show')
    end
  end
end
