# frozen_string_literal: true

require 'nokogiri'
require 'tmpdir'

RSpec.describe Jekyll::Spaceship::Artwork::Look do
  let(:color) { Jekyll::Spaceship::Artwork::Color }
  let(:styles) { Jekyll::Spaceship::Artwork::Styles }
  let(:templates) { Jekyll::Spaceship::Artwork::Templates }

  def style(name)
    aurora = styles.builtin_settings('aurora')
    aurora.merge(styles.builtin_settings(name)) { |key, a, b| key == 'palette' ? a.merge(b) : b }
  end

  def look(name, mode)
    settings = style(name)
    { 'style' => name, 'settings' => settings, 'color' => mode, 'palette' => settings['palette'],
      'font_family' => 'sans-serif' }
  end

  describe Jekyll::Spaceship::Artwork::Color do
    it 'reads #rgb and #rrggbb, and nothing else' do
      expect(%w[#fff #E11D48].map { |c| described_class.hex?(c) }).to eq([true, true])
      expect(['red', '#ffff', 'e11d48', nil, 5].map { |c| described_class.hex?(c) }).to all(be(false))
      expect(described_class.normalize('#ABC')).to eq('#aabbcc')
    end

    it 'goes to HSL and back' do
      %w[#e11d48 #fde047 #0f172a #38bdf8 #777777].each do |hex|
        expect(described_class.from_hsl(*described_class.hsl(hex))).to be_within_rgb(hex)
      end
    end

    it 'measures WCAG contrast' do
      expect(described_class.contrast('#ffffff', '#000000')).to be_within(0.01).of(21)
      expect(described_class.contrast('#777777', '#ffffff')).to be_within(0.05).of(4.48)
    end

    it 'picks text that reads on any colour' do
      %w[#ffffff #000000 #777777 #fde047 #e11d48 #0000ff #00ff00].each do |surface|
        expect(described_class.contrast(described_class.text(surface, '#f8fafc'), surface)).to be >= 4.5
      end
    end
  end

  RSpec::Matchers.define :be_within_rgb do |expected|
    match do |actual|
      Jekyll::Spaceship::Artwork::Color.rgb(actual).zip(Jekyll::Spaceship::Artwork::Color.rgb(expected))
                                       .all? { |a, b| (a - b).abs <= 2 }
    end
  end

  describe Jekyll::Spaceship::Artwork::Seed do
    it 'draws the colours of a hex colour from its hue, keeping it as color' do
      seed = described_class.from_hex('#e11d48', 'Hello')
      expect(seed['color']).to eq('#e11d48')
      %w[color2 color3 dark].each { |key| expect(seed[key]).to match(/\A#\h{6}\z/) }
      expect(seed['hue']).to eq(color.hsl('#e11d48').first)
      expect(seed['shapes']).to eq(described_class.for('Hello')['shapes'])
      expect(described_class.from_hex('#fd4', 'x')['color']).to eq('#ffdd44')
    end
  end

  describe 'contrast' do
    titles = ['Hello', 'Building a fast static site', '使用 Jekyll 构建个人博客', 'Zebra', 'Quiet', 'Lemon tree', 'Mint']
    modes = ['seeded', 'brand', '#e11d48', '#fde047', '#000000', '#ffffff', '#777777', '#22c55e']

    Jekyll::Spaceship::Artwork::Styles::BUILTIN.each do |name|
      it "keeps the title of #{name} at WCAG AA (4.5:1) in every colour mode" do
        titles.product(modes).each do |title, mode|
          vars = templates.variables(title, { 'width' => 1200, 'height' => 630, 'max_lines' => 3 }, look(name, mode))
          surface = vars['surface']
          worst = [surface, vars['surface2'], color.mix(vars['surface2'], vars['text_color'], 0.08),
                   vars['tint']].map { |bg| color.contrast(vars['text_color'], bg) }.min
          expect(worst).to be >= 4.5, "#{name} #{mode} #{title}: #{worst.round(2)}"
          expect(color.contrast(vars['muted_color'], surface)).to be >= 4.5
          expect(color.contrast(vars['mark_color'], surface)).to be >= 3.0 unless surface == vars['mark_color']
          next if mode == 'seeded' && name == 'aurora' # kept as it was: white initials

          expect(color.contrast(vars['on_color'] == '#fff' ? '#ffffff' : vars['on_color'], vars['seed']['color']))
            .to be >= 3.0
        end
      end
    end

    it 'keeps text reading over a page image of any colour, under the overlay' do
      modes.each do |mode|
        vars = templates.variables('Hi', { 'width' => 1200, 'height' => 630, 'max_lines' => 3 }, look('light', mode),
                                   image: 'data:image/png;base64,AA==')
        %w[#ffffff #000000 #ff0000].each do |photo|
          behind = color.mix(photo, vars['surface'], vars['image']['opacity'])
          expect(color.contrast(vars['text_color'], behind)).to be >= 4.5
        end
      end
    end
  end

  describe 'layout' do
    it 'scales a 1200x630 design to any size, and wraps by width' do
      card = described_class.layout(1200, 630, style('aurora'), false)
      expect(card).to include('scale' => 1.0, 'pad' => 100, 'pad_y' => 65, 'title_size' => 64, 'line_height' => 78,
                              'wrap' => 22, 'x' => 100)
      square = described_class.layout(1080, 1080, style('aurora'), false)
      expect(square['scale']).to eq(1.2)
      expect(described_class.layout(1500, 500, style('aurora'), false)['wrap']).to be > 22
      expect(described_class.layout(400, 400, style('aurora'), false)['wrap']).to be < 22
    end

    it 'squeezes a line that may not fit with textLength, and no other' do
      spec = { 'width' => 1200, 'height' => 630, 'max_lines' => 3 }
      long = templates.variables('WWWWWWWWWWWWWWWWWWWWWW', spec)
      short = templates.variables('Hi', spec)
      expect(long['title_lines'].first).to eq('text' => 'WWWWWWWWWWWWWWWWWWWWWW', 'fit_width' => 1000)
      expect(short['title_lines'].first).to eq('text' => 'Hi', 'fit_width' => nil)
      svg = ->(vars) { Nokogiri::XML(templates.render(templates.builtin('card'), vars)).at('tspan') }
      expect(svg.call(long).attributes.slice('textLength', 'lengthAdjust').transform_values(&:value))
        .to eq('textLength' => '1000', 'lengthAdjust' => 'spacingAndGlyphs')
      expect(svg.call(short)['textLength']).to be_nil
    end

    it 'mirrors right-to-left titles' do
      expect(described_class.rtl?('كيف تبني مدونة')).to be(true)
      expect(described_class.rtl?('איך לבנות בלוג')).to be(true)
      expect(described_class.rtl?('Jekyll مدونة')).to be(false)
      expect(described_class.layout(1200, 630, style('aurora'), true)).to include('x' => 1100, 'end_x' => 100)
    end
  end

  describe 'rules' do
    def doc(data, path = '_posts/2024-01-01-a.md')
      Struct.new(:data, :relative_path).new(data, path)
    end

    let(:rules) do
      [{ 'categories' => ['news'], 'style' => 'bold' }, { 'path' => '_posts/2023-*', 'style' => 'minimal' },
       { 'collections' => ['docs'], 'layouts' => ['doc'], 'style' => 'light' }, { 'tags' => ['x'], 'color' => 'brand' }]
    end

    it 'gives the first rule all of whose keys match' do
      expect(described_class.rule(rules, doc('categories' => %w[a news]), 'posts')['style']).to eq('bold')
      expect(described_class.rule(rules, doc({}, '_posts/2023-05-01-b.md'), 'posts')['style']).to eq('minimal')
      expect(described_class.rule(rules, doc({ 'layout' => 'doc' }, '_docs/a.md'), 'docs')['style']).to eq('light')
      expect(described_class.rule(rules, doc({ 'layout' => 'page' }, '_docs/a.md'), 'docs')).to be_nil
      expect(described_class.rule(rules, doc('tags' => 'x'), 'posts')['color']).to eq('brand')
    end
  end

  describe 'every built-in style' do
    sizes = [[1200, 630], [1080, 1080], [1080, 1920], [1500, 500], [400, 400]]
    titles = ['Hi', 'A very long title about static sites, themes, plugins and deployment that goes on and on',
              '使用 Jekyll 构建个人博客的完整指南：从零开始搭建、配置主题、写作与部署', 'كيف تبني مدونة سريعة', 'Ship 🚀 it ✨']

    Jekyll::Spaceship::Artwork::Styles::BUILTIN.each do |name|
      it "#{name} draws valid SVG at every size, inside it, for any title" do
        %w[card background thumbnail].product(sizes, titles).each do |artwork, (width, height), title|
          spec = { 'width' => width, 'height' => height, 'max_lines' => 3, 'show' => %w[site date author tags] }
          vars = templates.variables(title, spec, look(name, 'seeded'), site: { 'title' => 'A & B' },
                                                                        date: Time.utc(2024, 3, 9), author: 'Ann',
                                                                        tags: %w[a b])
          svg = templates.render(templates.builtin(artwork, name), vars)
          doc = Nokogiri::XML(svg) { |config| config.strict }
          expect([doc.root['width'], doc.root['height']]).to eq([width.to_s, height.to_s])
          expect(doc.root['viewBox']).to eq("0 0 #{width} #{height}")
          doc.css('text, tspan').each do |node|
            next unless node['x'] && node['y']

            expect(node['x'].to_f).to be_between(0, width), "#{name} #{artwork} #{width}x#{height} #{title}"
            expect(node['y'].to_f).to be_between(0, height), "#{name} #{artwork} #{width}x#{height} #{title}"
          end
          if artwork == 'card'
            lines = doc.css('tspan').map { |t| t['y'].to_i }
            size = vars['layout']['title_size']
            expect(lines.first - size).to be > vars['layout']['pad'], "#{name} #{width}x#{height} #{title}"
            expect(doc.to_s).to include('direction="rtl"') if vars['rtl']
          end
        end
      end
    end

    it 'leaves no gap or stray separator without a date, author or site title' do
      styles::BUILTIN.each do |name|
        spec = { 'width' => 1200, 'height' => 630, 'max_lines' => 3, 'show' => %w[site date author tags] }
        svg = templates.render(templates.builtin('card', name), templates.variables('Hi', spec, look(name, 'seeded')))
        texts = Nokogiri::XML(svg).css('text').map(&:text).map(&:strip)
        expect(texts.join).not_to include('·')
        expect(texts.reject(&:empty?)).to eq(['Hi']), name
      end
    end
  end

  describe Jekyll::Spaceship::Artwork::Locale do
    let(:date) { Time.utc(2024, 3, 9) }

    it 'writes dates in the site\'s language, or in its format' do
      expect(described_class.date(date, nil, nil)).to eq('Mar 9, 2024')
      expect(described_class.date(date, nil, 'zh')).to eq('2024年3月9日')
      expect(described_class.date(date, nil, 'ko')).to eq('2024년 3월 9일')
      expect(described_class.date(date, nil, 'fr')).to eq('9 mars 2024')
      expect(described_class.date(date, nil, 'de')).to eq('9. März 2024')
      expect(described_class.date(date, nil, 'es')).to eq('9 de marzo de 2024')
      expect(described_class.date(date, '%d/%m/%Y', 'fr')).to eq('09/03/2024')
      expect(described_class.date(nil, nil, nil)).to be_nil
    end

    it 'reads the language of lang or locale' do
      expect(described_class.language('lang' => 'zh-CN')).to eq('zh')
      expect(described_class.language('locale' => 'fr_FR')).to eq('fr')
      expect(described_class.language('lang' => 'pt-BR')).to be_nil
    end
  end

  describe Jekyll::Spaceship::Artwork::DataUri do
    around do |example|
      Dir.mktmpdir do |dir|
        @dir = File.join(dir, 'site')
        FileUtils.mkdir_p(File.join(@dir, 'assets'))
        File.binwrite(File.join(@dir, 'assets/logo.png'), "\x89PNG\r\n\x1A\n".b + ('x' * 10))
        File.write(File.join(@dir, 'assets/logo.svg'), '<svg xmlns="http://www.w3.org/2000/svg"/>')
        File.write(File.join(@dir, 'assets/fake.png'), 'not an image')
        File.write(File.join(dir, 'secret.png'), "\x89PNG\r\n\x1A\n")
        File.symlink(File.join(dir, 'secret.png'), File.join(@dir, 'assets/link.png'))
        example.run
      end
    end

    let(:site) { Struct.new(:source).new(@dir) }

    it 'embeds images of the site, checked by their content' do
      expect(described_class.read(site, '/assets/logo.png').first).to start_with('data:image/png;base64,')
      expect(described_class.read(site, 'assets/logo.svg').first).to start_with('data:image/svg+xml;base64,')
      expect(described_class.read(site, '/assets/fake.png')).to eq([nil, 'is not a PNG, JPEG or SVG image'])
    end

    it 'refuses URLs, paths and links out of the site, and large files' do
      ['https://example.com/a.png', '//example.com/a.png', '../secret.png', '/assets/../../secret.png',
       '/assets/link.png', '/none.png', 'file:///etc/passwd'].each do |path|
        expect(described_class.read(site, path)).to eq([nil, 'is not a file of the site']), path
      end
      expect(described_class.read(site, '/assets/logo.png', max_bytes: 4).last).to include('larger than')
    end
  end

  describe Jekyll::Spaceship::Parallel do
    it 'maps items in their order, with up to `jobs` threads at once' do
      running = 0
      most = 0
      lock = Mutex.new
      result = described_class.map((1..8).to_a, 4) do |n|
        lock.synchronize { most = [most, running += 1].max }
        sleep 0.02
        lock.synchronize { running -= 1 }
        n * 2
      end
      expect(result).to eq((1..8).map { |n| n * 2 })
      expect(most).to be_between(2, 4)
      expect(described_class.map([1, 2], 1) { |n| n + 1 }).to eq([2, 3])
    end
  end
end
