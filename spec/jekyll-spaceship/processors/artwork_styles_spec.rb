# frozen_string_literal: true

require 'nokogiri'

# Styles, rules, colours, locale, branding, page kinds, formats, fonts and
# parallel conversion of the artwork processor
RSpec.describe Jekyll::Spaceship::ArtworkProcessor do
  include SiteHelpers

  let(:fixtures) { File.expand_path('../../fixtures/artwork', __dir__) }

  before { Jekyll::Spaceship::Artwork::Renderer.memory.clear }
  after { @built&.cleanup }

  def build(files, options = {}, more = {})
    options = { 'artworks' => { 'card' => { 'format' => 'svg' } } }.merge(options) do |key, a, b|
      key == 'artworks' ? a.merge(b) { |_, x, y| x.is_a?(Hash) && y.is_a?(Hash) ? x.merge(y) : y } : b
    end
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
    (@built.site.documents + @built.site.pages).find do |d|
      d.data['slug'] == slug || (d.respond_to?(:basename_without_ext) ? d.basename_without_ext : d.basename).end_with?(slug)
    end
  end

  def artwork(slug)
    doc(slug).data['artwork']
  end

  def svg(slug, name = 'card')
    File.read(File.join(@built.dir, '_site', artwork(slug)[name]['url']))
  end

  def xml(slug, name = 'card')
    Nokogiri::XML(svg(slug, name)) { |config| config.strict }
  end

  describe 'the default style' do
    # the card moved into the centre safe area; the rest is as before styles
    it 'draws the background and thumbnail exactly as before styles, for a fixed page' do
      build('_posts/2024-03-09-fixed.md' => post('Building a fast static site', 'author' => 'Ann',
                                                                                'tags' => '[jekyll, ruby]'),
            '_posts/2024-03-10-cjk.md' => post('使用 Jekyll 构建个人博客的完整指南：从零开始搭建、配置主题、写作与部署'))
      %w[fixed cjk].product(%w[background thumbnail]).each do |slug, name|
        expect(svg(slug, name)).to eq(File.read(File.join(fixtures, "aurora-#{slug}-#{name}.svg"))), "#{slug} #{name}"
      end
    end
  end

  describe 'alt text' do
    it 'is the title and the site\'s title, or an alt template\'s' do
      build({ '_posts/2024-01-01-a.md' => post('A & B', 'author' => 'Ann') },
            'artworks' => { 'thumbnail' => { 'alt' => '{{ title }} by {{ author }} ({{ site.title }})' } })
      expect(artwork('a')['card']['alt']).to eq('A & B – My blog')
      expect(artwork('a')['thumbnail']['alt']).to eq('A & B by Ann (My blog)')
    end

    it 'is the title alone without a site title' do
      build({ '_posts/2024-01-01-a.md' => post('A') }, {}, config: { 'title' => nil })
      expect(artwork('a')['card']['alt']).to eq('A')
    end

    it 'warns of an alt template Liquid can\'t parse' do
      log = logged { build_processor(described_class, 'artworks' => { 'card' => { 'alt' => '{% if %}' } }) }
      expect(log).to include('artworks.card.alt')
    end
  end

  describe 'file size' do
    it 'warns once of files over max_bytes, naming the largest' do
      allow(Jekyll::Spaceship::Artwork::Renderer).to receive(:locate) { |name| name == 'resvg' ? '/bin/resvg' : nil }
      allow(Jekyll::Spaceship::LocalDiagram).to receive(:capture) do |*command, stdin_data:, timeout:|
        File.binwrite(command.last, png_bytes(4, 2) + ('x' * (command[-3].length * 1000)))
        ['', '', instance_double(Process::Status, success?: true)]
      end
      log = logged do
        build({ '_posts/2024-01-01-a.md' => post('A'), '_posts/2024-01-02-b.md' => post('B') },
              'artworks' => { 'card' => { 'format' => 'png', 'max_bytes' => 1000 } })
      end
      expect(log.scan('max_bytes').size).to eq(1)
      expect(log).to include('artworks.card: 1 file(s) over max_bytes (1000 bytes)', 'format: jpeg')
    end

    it 'keeps quiet under max_bytes, and without it' do
      log = logged { build({ '_posts/2024-01-01-a.md' => post('A') }) }
      expect(log).not_to include('max_bytes')
    end
  end

  describe 'styles' do
    def look(slug, name = 'card')
      svg(slug, name)
    end

    it 'uses the site-wide style, and an artwork\'s own' do
      build({ '_posts/2024-01-01-a.md' => post('A') },
            'style' => 'light', 'artworks' => { 'thumbnail' => { 'style' => 'bold' } })
      expect(svg('a')).to include('fill="#f8fafc"') # light's background
      expect(svg('a', 'thumbnail')).to include('font-weight="900"') # bold's initials
    end

    it 'warns once of an unknown style and uses aurora' do
      log = logged do
        build({ '_posts/2024-01-01-a.md' => post('A'), '_posts/2024-01-02-b.md' => post('B') }, 'style' => 'neon')
      end
      expect(log.scan('"neon"').size).to eq(1)
      expect(svg('a')).to include('fill="#0f172a"')
    end

    it 'reads a style of the site, its missing files taken from aurora, and its style.yml' do
      build({ '_artwork/mine/card.svg' => '<svg xmlns="http://www.w3.org/2000/svg" data-style="{{ style }}" ' \
                                          'fill="{{ palette.background }}" font-family="{{ font_family }}"/>',
              '_artwork/mine/style.yml' => "palette:\n  background: '#123456'\nfont_family: Mono\nsurface: nope\n",
              '_posts/2024-01-01-a.md' => post('A') }, 'style' => 'mine')
      expect(svg('a')).to eq('<svg xmlns="http://www.w3.org/2000/svg" data-style="mine" fill="#123456" font-family="Mono"/>')
      expect(svg('a', 'thumbnail')).to include('<text') # aurora's
    end

    it 'warns of a bad style.yml value' do
      log = logged do
        build({ '_artwork/mine/style.yml' => "surface: nope\n", '_posts/2024-01-01-a.md' => post('A') },
              'style' => 'mine')
      end
      expect(log).to include('_artwork/mine/style.yml: surface')
    end

    it 'lets an artwork\'s own template win over the style' do
      build({ '_artwork/hero.svg' => '<svg xmlns="http://www.w3.org/2000/svg">{{ style }}</svg>',
              '_posts/2024-01-01-a.md' => post('A') },
            'style' => 'bold', 'artworks' => { 'card' => { 'template' => '_artwork/hero.svg' } })
      expect(svg('a')).to eq('<svg xmlns="http://www.w3.org/2000/svg">bold</svg>')
    end
  end

  describe 'rules and front matter' do
    let(:rules) do
      { 'style' => 'light',
        'rules' => [{ 'categories' => ['news'], 'style' => 'bold' }, { 'categories' => ['news'], 'style' => 'minimal' },
                    { 'path' => '_posts/2023-*', 'color' => '#22c55e' }] }
    end

    def style_of(slug, name = 'card')
      svg = svg(slug, name)
      return 'bold' if svg.include?('font-weight="900"')
      return 'minimal' if svg.include?('font-weight="800"')

      svg.include?('fill="#f8fafc"/>') ? 'light' : 'aurora'
    end

    it 'gives matching pages the first matching rule\'s look' do
      build({ '_posts/2024-01-01-a.md' => post('A', 'categories' => '[news]'),
              '_posts/2024-01-02-b.md' => post('B'),
              '_posts/2023-01-01-c.md' => post('C') }, rules)
      expect(style_of('a')).to eq('bold')
      expect(style_of('b')).to eq('light')
      expect(svg('c')).to include('#22c55e')
    end

    it 'lets the page\'s front matter win, for all its artworks or one' do
      build({ '_posts/2024-01-01-a.md' => post('A', 'categories' => '[news]',
                                                    'artwork' => "{ style: minimal, color: '#e11d48', card: { style: aurora } }") },
            rules)
      expect(style_of('a')).to eq('aurora')
      expect(style_of('a', 'thumbnail')).to eq('minimal')
      expect(svg('a')).to include('#e11d48')
    end

    it 'keeps false, card: false and card: /path.png working beside settings' do
      build({ '_posts/2024-01-01-a.md' => post('A', 'artwork' => '{ style: bold, card: false, thumbnail: /t.png }') })
      expect(artwork('a').keys).to eq(%w[background thumbnail])
      expect(artwork('a')['thumbnail']['url']).to eq('/t.png')
    end

    it 'warns of a bad front matter colour or style, and ignores it' do
      log = logged { build('_posts/2024-01-01-a.md' => post('A', 'artwork' => '{ color: red, style: "../x" }')) }
      expect(log).to include('artwork.color', 'artwork.style')
      expect(svg('a')).to include('fill="#0f172a"')
    end
  end

  describe 'colour' do
    it 'uses the brand colour: palette.accent' do
      build({ '_posts/2024-01-01-a.md' => post('A') }, 'color' => 'brand', 'palette' => { 'accent' => '#7C3AED' })
      expect(svg('a')).to include('stop-color="#7c3aed"')
    end

    it 'reads a hex colour, and warns of a bad one' do
      build({ '_posts/2024-01-01-a.md' => post('A') }, 'color' => '#e11d48')
      expect(svg('a')).to include('stop-color="#e11d48"')
      log = logged { build_processor(described_class, 'color' => 'reddish', 'rules' => [{ 'color' => '#12' }]) }
      expect(log).to include('color can\'t be "reddish"', 'rules[0].color')
    end

    it 'picks dark text on a light brand colour in bold' do
      build({ '_posts/2024-01-01-a.md' => post('A') }, 'style' => 'bold', 'color' => '#fde047')
      expect(xml('a').at('text')['font-weight']).to eq('800')
      expect(xml('a').at('g')['fill']).not_to eq('#ffffff')
    end

    it 're-renders when the colour changes' do
      build({ '_posts/2024-01-01-a.md' => post('A') }, 'color' => '#e11d48')
      first = artwork('a')['card']['url']
      @built.cleanup
      build({ '_posts/2024-01-01-a.md' => post('A') }, 'color' => '#2563eb')
      expect(artwork('a')['card']['url']).not_to eq(first)
    end
  end

  describe 'template variables' do
    it 'gives the description, categories, collection and front matter, escaped' do
      template = '<svg>{{ description }}|{{ categories | join: "," }}|{{ collection }}|{{ page.mood }}|' \
                 '{{ page.list | join: "+" }}|{{ page.content }}{{ page.hash }}|{{ page.title }}</svg>'
      long = "#{'word ' * 40}end"
      build({ '_artwork/t.svg' => template,
              '_posts/2024-01-01-a.md' => post('A & B', 'description' => long, 'categories' => '[x, y]',
                                                        'mood' => '"<calm>"', 'list' => '[a, b]',
                                                        'hash' => '{ k: v }') },
            'artworks' => { 'card' => false, 'background' => false, 'thumbnail' => false,
                            't' => { 'template' => '_artwork/t.svg' } })
      description, categories, collection, mood, list, hidden, title = svg('a', 't')[5..-7].split('|')
      expect(description.length).to be <= 161
      expect(description).to end_with('…')
      expect([categories, collection, mood, list, hidden, title])
        .to eq(['x,y', 'posts', '&lt;calm&gt;', 'a+b', '', 'A &amp; B'])
    end
  end

  describe 'pages' do
    it 'gives the site\'s HTML pages artworks with collections: [pages]' do
      build({ 'about.md' => post('About'), 'feed.xml' => "---\n---\n<x/>", '_posts/2024-01-01-a.md' => post('A') },
            'collections' => %w[pages posts])
      expect(artwork('about').keys).to eq(%w[card background thumbnail])
      expect(doc('a').data['artwork']).to be_a(Hash)
      expect(@built.site.pages.find { |p| p.name == 'feed.xml' }.data['artwork']).to be_nil
    end

    it 'leaves out pages of a paginator' do
      build({ 'index.html' => "---\nlayout: default\ntitle: Home\n---\n{% for p in paginator.posts %}{% endfor %}",
              'list.md' => post('List', 'pagination' => '{ enabled: true }') },
            'collections' => %w[pages])
      expect(doc('index').data['artwork']).to be_nil
      expect(doc('list').data['artwork']).to be_nil
    end

    it 'gives drafts, future and unpublished pages artworks when the site builds them' do
      build({ '_drafts/d.md' => post('Draft'),
              '_posts/2999-01-01-f.md' => post('Future'),
              '_posts/2024-01-01-u.md' => post('Unpublished', 'published' => 'false') },
            {}, config: { 'show_drafts' => true, 'future' => true, 'unpublished' => true })
      %w[d f u].each { |slug| expect(artwork(slug).keys).to include('card') }
    end

    it 'leaves future and unpublished pages to the site, which leaves them out by default' do
      build({ '_posts/2999-01-01-f.md' => post('Future'),
              '_posts/2024-01-01-u.md' => post('Unpublished', 'published' => 'false'),
              '_posts/2024-01-02-a.md' => post('A') })
      expect(@built.site.posts.docs.map { |d| d.data['title'] }).to eq(['A'])
    end

    it 'falls back to the slug, then the file name, without a title' do
      build({ 'no-title.md' => "---\nlayout: default\n---\nBody\n",
              'b.md' => "---\nlayout: default\nslug: my-slug\n---\nBody\n" }, 'collections' => %w[pages])
      expect(artwork('no-title')['card']['alt']).to eq('no-title – My blog')
      expect(artwork('my-slug')['card']['alt']).to eq('my-slug – My blog')
    end
  end

  describe 'date' do
    it 'writes the date in the site\'s language, or in date_format' do
      build({ '_posts/2024-03-09-a.md' => post('A') }, {}, config: { 'lang' => 'zh-CN' })
      expect(svg('a')).to include('2024年3月9日')
      @built.cleanup
      build({ '_posts/2024-03-09-a.md' => post('A') }, { 'date_format' => '%Y/%m/%d' }, config: { 'lang' => 'zh' })
      expect(svg('a')).to include('2024/03/09')
    end
  end

  describe 'branding' do
    let(:logo) { '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 2 2"><circle cx="1" cy="1" r="1"/></svg>' }

    it 'embeds the logo of the site next to its title' do
      build({ 'assets/logo.svg' => logo, '_posts/2024-01-01-a.md' => post('A') }, 'logo' => '/assets/logo.svg')
      image = xml('a').at('image')
      expect(image['href']).to start_with('data:image/svg+xml;base64,')
      expect(svg('a')).to include('My blog')
    end

    it 'leaves out a logo outside the site, with a warning' do
      log = logged { build({ '_posts/2024-01-01-a.md' => post('A') }, 'logo' => '../../etc/passwd') }
      expect(log).to include('logo ../../etc/passwd is not a file of the site')
      expect(xml('a').at('image')).to be_nil
    end

    it 'draws the page\'s own local image behind an artwork with image_background' do
      png = png_bytes(2, 2)
      build({ 'img/a.png' => png, '_posts/2024-01-01-a.md' => post('A', 'image' => '/img/a.png'),
              '_posts/2024-01-02-b.md' => post('B', 'image' => 'https://example.com/b.png') },
            'artworks' => { 'background' => { 'image_background' => true } })
      expect(xml('a', 'background').at('image')['href']).to eq("data:image/png;base64,#{[png].pack('m0')}")
      expect(xml('b', 'background').at('image')).to be_nil
      expect(xml('a', 'thumbnail').at('image')).to be_nil
    end
  end

  describe 'output' do
    def stub_converter(calls = [], lock = Mutex.new, delay: 0)
      allow(Jekyll::Spaceship::LocalDiagram).to receive(:capture) do |*command, stdin_data:, timeout:, env: nil|
        lock.synchronize { calls << [command, env] }
        sleep delay
        output = command.find { |arg| arg.to_s.match?(/artwork\.(png|jpg|webp)\z/) && !File.exist?(arg) } || command.last
        File.binwrite(output, output.end_with?('.jpg') ? "\xFF\xD8\xFF#{command.length}".b : png_bytes(4, 2))
        ['', '', instance_double(Process::Status, success?: true)]
      end
      calls
    end

    def locate(found)
      allow(Jekyll::Spaceship::Artwork::Renderer).to receive(:locate) { |name| found[name] }
    end

    it 'makes JPEG with magick' do
      calls = stub_converter
      locate('magick' => '/bin/magick')
      build({ '_posts/2024-01-01-a.md' => post('A') }, 'artworks' => { 'card' => { 'format' => 'jpeg' } })
      expect(artwork('a')['card']).to include('type' => 'image/jpeg')
      expect(artwork('a')['card']['url']).to end_with('.jpg')
      expect(calls.size).to eq(1)
    end

    it 'turns the PNG of rsvg-convert into WebP with magick, or writes PNG without it, with one warning' do
      calls = stub_converter
      locate('rsvg-convert' => '/bin/rsvg-convert', 'magick' => '/bin/magick')
      build({ '_posts/2024-01-01-a.md' => post('A') }, 'artworks' => { 'card' => { 'format' => 'webp' } })
      expect(artwork('a')['card']['type']).to eq('image/webp')
      expect(calls.map { |command, _| File.basename(command.first) }).to eq(%w[rsvg-convert magick])

      @built.cleanup
      Jekyll::Spaceship::Artwork::Renderer.memory.clear
      locate('rsvg-convert' => '/bin/rsvg-convert')
      log = logged do
        build({ '_posts/2024-01-01-a.md' => post('A'), '_posts/2024-01-02-b.md' => post('B') },
              'artworks' => { 'card' => { 'format' => 'jpeg' } }, config: { 'cache_dir' => '.none' })
      end
      expect(log.scan('need ImageMagick').size).to eq(1)
      expect(artwork('a')['card']['type']).to eq('image/png')
    end

    it 'keeps the baseurl out of the url, and in og:image' do
      stub_converter
      locate('rsvg-convert' => '/bin/rsvg-convert')
      layout = '<html><head>{% seo %}</head><body>{{ content }}</body></html>'
      saved = SeoHelpers.use_spaceship_tag
      build({ '_layouts/default.html' => layout, '_posts/2024-01-01-a.md' => post('A') },
            { 'artworks' => { 'card' => { 'format' => 'png' } } },
            processors: %w[artwork-processor seo-processor], config: { 'baseurl' => '/blog' })
      url = artwork('a')['card']['url']
      expect(url).to start_with('/assets/artwork/card/')
      expect(@built.html('2024/01/01/a.html').at('meta[property="og:image"]')['content'])
        .to eq("https://example.com/blog#{url}")
      expect(File).to exist(File.join(@built.dir, '_site', url))
    ensure
      SeoHelpers.restore_tag(saved)
    end

    it 'keeps working with incremental builds, and re-renders a changed title' do
      calls = stub_converter
      locate('rsvg-convert' => '/bin/rsvg-convert')
      build({ '_posts/2024-01-01-a.md' => post('A') }, { 'artworks' => { 'card' => { 'format' => 'png' } } },
            config: { 'incremental' => true })
      first = artwork('a')['card']['url']
      @built.site.process
      expect(calls.size).to eq(1)
      expect(File).to exist(File.join(@built.dir, '_site', artwork('a')['card']['url']))
      File.write(File.join(@built.dir, '_posts/2024-01-01-a.md'), post('Changed'))
      @built.site.process
      expect(calls.size).to eq(2)
      expect(artwork('a')['card']['alt']).to eq('Changed – My blog')
      expect(File).to exist(File.join(@built.dir, '_site', first))
    end
  end

  describe 'fonts' do
    def stub_converter(calls)
      allow(Jekyll::Spaceship::LocalDiagram).to receive(:capture) do |*command, stdin_data:, timeout:, env: nil|
        calls << [command, env]
        File.binwrite(command.find { |a| a.to_s.end_with?('artwork.png') }, png_bytes(4, 2))
        ['', '', instance_double(Process::Status, success?: true)]
      end
    end

    let(:files) { { 'fonts/a.ttf' => 'font one', '_posts/2024-01-01-a.md' => post('A') } }
    let(:png) { { 'fonts' => 'fonts', 'artworks' => { 'card' => { 'format' => 'png' } } } }

    it 'gives resvg the folder of fonts' do
      calls = []
      stub_converter(calls)
      allow(Jekyll::Spaceship::Artwork::Renderer).to receive(:locate) { |name| name == 'resvg' ? '/bin/resvg' : nil }
      build(files, png)
      command, env = calls.first
      expect(command[1, 2]).to eq(['--use-fonts-dir', File.realpath(File.join(@built.dir, 'fonts'))])
      expect(env).to be_nil
    end

    it 'gives rsvg-convert a fontconfig file naming the folder, for its command only' do
      calls = []
      stub_converter(calls)
      allow(Jekyll::Spaceship::Artwork::Renderer).to receive(:locate) { |name| name == 'rsvg-convert' ? '/bin/rsvg-convert' : nil }
      build(files, png)
      _, env = calls.first
      expect(File.read(env['FONTCONFIG_FILE'])).to include("<dir>#{File.realpath(File.join(@built.dir, 'fonts'))}</dir>")
      expect(ENV['FONTCONFIG_FILE']).not_to eq(env['FONTCONFIG_FILE'])
    end

    it 'converts again when a font file changes' do
      calls = []
      stub_converter(calls)
      allow(Jekyll::Spaceship::Artwork::Renderer).to receive(:locate) { |name| name == 'resvg' ? '/bin/resvg' : nil }
      build(files, png)
      @built.site.process
      expect(calls.size).to eq(1)
      File.write(File.join(@built.dir, 'fonts/a.ttf'), 'font two')
      @built.site.process
      expect(calls.size).to eq(2)
    end

    it 'warns once on CI of titles needing fonts, without fonts:' do
      calls = []
      stub_converter(calls)
      allow(Jekyll::Spaceship::Artwork::Renderer).to receive(:locate) { |name| name == 'resvg' ? '/bin/resvg' : nil }
      stub_const('ENV', ENV.to_h.merge('CI' => 'true'))
      log = logged do
        build({ '_posts/2024-01-01-a.md' => post('你好'), '_posts/2024-01-02-b.md' => post('مرحبا') },
              'artworks' => { 'card' => { 'format' => 'png' } })
      end
      expect(log.scan('fonts-noto-cjk').size).to eq(1)
    end
  end

  describe 'parallel conversion' do
    it 'converts N pages with N calls side by side, making the same files as one at a time' do
      lock = Mutex.new
      running = 0
      most = 0
      calls = 0
      allow(Jekyll::Spaceship::Artwork::Renderer).to receive(:locate) { |name| name == 'resvg' ? '/bin/resvg' : nil }
      allow(Jekyll::Spaceship::LocalDiagram).to receive(:capture) do |*command, stdin_data:, timeout:|
        lock.synchronize { most = [most, running += 1].max }
        sleep 0.03
        File.binwrite(command.last, png_bytes(File.size(command[-2]), 2))
        lock.synchronize { running -= 1; calls += 1 }
        ['', '', instance_double(Process::Status, success?: true)]
      end
      files = (1..6).to_h { |n| ["_posts/2024-01-0#{n}-p#{n}.md", post("Post #{n}")] }
      urls = [4, 1].map do |jobs|
        Jekyll::Spaceship::Artwork::Renderer.memory.clear
        calls = 0
        build(files, { 'jobs' => jobs, 'artworks' => { 'card' => { 'format' => 'png' } } },
              config: { 'cache_dir' => ".cache-#{jobs}" })
        expect(calls).to eq(6)
        result = (1..6).map { |n| artwork("p#{n}")['card']['url'] }
        @built.cleanup
        result
      end
      expect(urls.first).to eq(urls.last)
      expect(most).to be > 1
    end
  end

  describe 'config' do
    it 'warns of bad rules, reserved names and new settings, named after them' do
      log = logged do
        build_processor(described_class,
                        'rules' => [5, { 'tags' => 5, 'weather' => 'x', 'style' => 'bold' }], 'jobs' => 0,
                        'fonts' => 5, 'style' => '../x', 'artworks' => { 'style' => { 'template' => 'x.svg' },
                                                                          'card' => { 'format' => 'tiff' } })
      end
      expect(log).to include('rules[0]', 'rules[1].tags', 'rules[1].weather', 'jobs', 'fonts', 'style can\'t be',
                             'artworks.style', 'artworks.card.format')
    end

    it 'accepts jpg as jpeg' do
      processor = build_processor(described_class, 'artworks' => { 'card' => { 'format' => 'jpg' } })
      expect(processor.config['artworks']['card']['format']).to eq('jpeg')
    end
  end

  describe 'review fixes' do
    def stub_png(calls = [])
      allow(Jekyll::Spaceship::LocalDiagram).to receive(:capture) do |*command, stdin_data:, timeout:, env: nil|
        calls << command
        output = command.find { |arg| arg.to_s.match?(/artwork\.(png|jpg|webp)\z/) && !File.exist?(arg) } || command.last
        File.binwrite(output, output.end_with?('.jpg') ? "\xFF\xD8\xFF".b : png_bytes(4, 2))
        ['', '', instance_double(Process::Status, success?: true)]
      end
      calls
    end

    def locate(found)
      allow(Jekyll::Spaceship::Artwork::Renderer).to receive(:locate) { |name| found[name] }
    end

    let(:png) { { 'artworks' => { 'card' => { 'format' => 'png' } } } }

    # the images of a build stay in memory for the next one (jekyll serve)
    it 'converts again when the converter changes' do
      calls = stub_png
      build({ '_posts/2024-01-01-a.md' => post('A') }, png.merge('command' => ['/bin/sh', '{input}', '{output}']))
      @built.cleanup
      build({ '_posts/2024-01-01-a.md' => post('A') }, png.merge('command' => ['/bin/sh', '{input}', '{output}']))
      expect(calls.size).to eq(1)
      @built.cleanup
      build({ '_posts/2024-01-01-a.md' => post('A') }, png.merge('command' => ['/bin/sh', '-x', '{input}', '{output}']))
      expect(calls.size).to eq(2)
    end

    it 'makes a JPEG once magick is there, after a build that had to write PNG' do
      stub_png
      locate('rsvg-convert' => '/bin/rsvg-convert')
      jpeg = { 'artworks' => { 'card' => { 'format' => 'jpeg' } } }
      build({ '_posts/2024-01-01-a.md' => post('A') }, jpeg)
      expect(artwork('a')['card']['type']).to eq('image/png')
      @built.cleanup
      locate('rsvg-convert' => '/bin/rsvg-convert', 'magick' => '/bin/magick')
      build({ '_posts/2024-01-01-a.md' => post('A') }, jpeg)
      expect(artwork('a')['card']['type']).to eq('image/jpeg')
    end

    it 'keeps images it can\'t cache, with one warning' do
      skip 'the disk cache needs Jekyll 4' unless defined?(Jekyll::Cache)
      stub_png
      locate('rsvg-convert' => '/bin/rsvg-convert')
      allow(File).to receive(:binwrite).and_call_original
      allow(File).to receive(:binwrite).with(%r{Jekyll--Spaceship/artwork/}, anything).and_raise(Errno::EACCES, 'cache')
      log = logged do
        build({ '_posts/2024-01-01-a.md' => post('A'), '_posts/2024-01-02-b.md' => post('B') }, png)
      end
      expect(log.scan("can't keep").size).to eq(1)
      expect(artwork('a')['card']['type']).to eq('image/png')
      expect(File).to exist(File.join(@built.dir, '_site', artwork('a')['card']['url']))
    end

    it 'keeps data URIs out of the SVGs it holds, putting them in as files are written' do
      logo = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 2 2"/>'
      build({ 'assets/logo.svg' => logo, 'img/a.png' => png_bytes(2, 2),
              '_posts/2024-01-01-a.md' => post('A', 'image' => '/img/a.png') },
            'logo' => '/assets/logo.svg',
            'artworks' => { 'card' => { 'skip_if_image' => false }, 'background' => { 'image_background' => true } })
      held = Jekyll::Spaceship::Artwork.files.values.join
      expect(held).not_to include('base64')
      expect(held).to include('spaceship-embed:')
      expect(svg('a', 'background')).to include("data:image/png;base64,#{[png_bytes(2, 2)].pack('m0')}")
      expect(svg('a')).to include('data:image/svg+xml;base64,')
      expect(svg('a')).not_to include('spaceship-embed:')
    end

    it 'gives templates raw text and an xml filter' do
      build({ '_artwork/t.svg' => '<svg>{{ raw.title | upcase | xml }}|{{ title }}|{{ raw.site.title | escape_xml }}</svg>',
              '_posts/2024-01-01-a.md' => post('A & b') },
            'artworks' => { 'card' => false, 'background' => false, 'thumbnail' => false,
                            't' => { 'template' => '_artwork/t.svg' } })
      expect(svg('a', 't')).to eq('<svg>A &amp; B|A &amp; b|My blog</svg>')
    end

    it 'reads no template through a link out of the site' do
      Dir.mktmpdir do |outside|
        File.write(File.join(outside, 'secret.svg'), '<svg>secret</svg>')
        dir = Dir.mktmpdir('spaceship-site')
        begin
          { '_layouts/default.html' => '{{ content }}', '_posts/2024-01-01-a.md' => post('A') }.each do |path, text|
            FileUtils.mkdir_p(File.dirname(File.join(dir, path)))
            File.write(File.join(dir, path), text)
          end
          FileUtils.mkdir_p(File.join(dir, '_artwork'))
          File.symlink(File.join(outside, 'secret.svg'), File.join(dir, '_artwork/link.svg'))
          reset_spaceship_processors
          options = { 'artworks' => { 'card' => { 'format' => 'svg' }, 'hero' => { 'template' => '_artwork/link.svg' } } }
          site = new_site(dir, 'jekyll-spaceship' => { 'processors' => ['artwork-processor'],
                                                       'artwork-processor' => options })
          log = logged { site.process }
          expect(log).to include('_artwork/link.svg')
          expect(site.posts.docs.first.data['artwork']).not_to have_key('hero')
        ensure
          FileUtils.rm_rf(dir)
        end
      end
    end

    it 'embeds no file the site excludes, and no SVG that isn\'t one' do
      build({ 'private/logo.png' => png_bytes(2, 2), 'assets/fake.svg' => '<html><svg></svg></html>',
              '_posts/2024-01-01-a.md' => post('A') },
            { 'logo' => '/private/logo.png' }, config: { 'exclude' => ['private'] })
      expect(xml('a').at('image')).to be_nil
      expect(Jekyll::Spaceship::Artwork::DataUri.read(@built.site, '/private/logo.png').last)
        .to eq('is not a file of the site')
      expect(Jekyll::Spaceship::Artwork::DataUri.read(@built.site, '/assets/fake.svg').last).to include('not a PNG')
    end

    it 'reads only regular font files inside the folder, and hashes them again only when they change' do
      Dir.mktmpdir do |outside|
        File.write(File.join(outside, 'x.ttf'), 'outside')
        build({ 'fonts/a.ttf' => 'font', 'fonts/big.otf' => 'x', '_posts/2024-01-01-a.md' => post('A') })
        File.symlink(File.join(outside, 'x.ttf'), File.join(@built.dir, 'fonts/link.ttf'))
        stub_const('Jekyll::Spaceship::Artwork::Fonts::MAX_BYTES', 3)
        fonts = Jekyll::Spaceship::Artwork::Fonts.new(@built.site, 'fonts')
        expect(fonts.files.map { |f| File.basename(f) }).to eq(%w[big.otf])
        expect(Digest::SHA256).to receive(:file).once.and_call_original
        2.times { Jekyll::Spaceship::Artwork::Fonts.new(@built.site, 'fonts').digest }
      end
    end

    it 'writes the fontconfig file in a folder of its own, never through a link' do
      build({ 'fonts/a.ttf' => 'font', '_posts/2024-01-01-a.md' => post('A') })
      fonts = Jekyll::Spaceship::Artwork::Fonts.new(@built.site, 'fonts')
      file = fonts.fontconfig(nil)
      expect(File.dirname(file)).not_to eq(Dir.tmpdir)
      Dir.mktmpdir do |cache|
        target = File.join(cache, 'target')
        File.write(target, 'keep')
        name = File.join(cache, "fonts-#{fonts.digest[0, 16]}.conf")
        File.symlink(target, name)
        written = Jekyll::Spaceship::Artwork::Fonts.new(@built.site, 'fonts').fontconfig(cache)
        expect(File.read(target)).to eq('keep')
        expect(File.symlink?(written)).to be(false)
        expect(File.read(written)).to include('<dir>')
      end
    end

    it 'parses an alt template once for all pages' do
      options = { 'artworks' => { 'card' => { 'format' => 'svg', 'alt' => '{{ title }}!' } } }
      allow(Liquid::Template).to receive(:parse).and_call_original
      build((1..4).to_h { |n| ["_posts/2024-01-0#{n}-p#{n}.md", post("P#{n}")] }.merge('_posts/2024-01-05-a.md' => post('A')),
            options)
      # checked once when the settings load, rendered from one parse
      expect(Liquid::Template).to have_received(:parse).with('{{ title }}!', anything).at_most(2).times
      expect(artwork('a')['card']['alt']).to eq('A!')
    end
  end
end
