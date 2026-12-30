# frozen_string_literal: true

require 'tmpdir'
require 'fileutils'

# #159: width and height of local images, and lazy loading
RSpec.describe Jekyll::Spaceship::ImageProcessor do

  ImageSpecSite = Struct.new(:source, :static_files, :baseurl, :config)
  ImageSpecStatic = Struct.new(:url, :path)
  ImageSpecPage = Struct.new(:site, :url)

  subject(:processor) { build_processor(Jekyll::Spaceship::ImageProcessor, config) }

  let(:image_size) { Jekyll::Spaceship::ImageProcessor::ImageSize }

  let(:config) { {} }
  let(:dir) { Dir.mktmpdir('spaceship-images') }
  let(:baseurl) { '' }
  let(:site_url) { 'https://example.com' }
  let(:page_url) { '/docs/guide.html' }

  after { FileUtils.remove_entry(dir) if File.directory?(dir) }

  # Write a file into the site source; files outside _private are static
  # files of the site.
  def write(path, bytes)
    file = File.join(dir, path)
    FileUtils.mkdir_p(File.dirname(file))
    File.binwrite(file, bytes)
    file
  end

  def site
    statics = Dir[File.join(dir, '**', '*')].select { |f| File.file?(f) }
    statics = statics.reject { |f| f.include?('/_private/') }.map do |f|
      ImageSpecStatic.new(f.delete_prefix(dir), f)
    end
    ImageSpecSite.new(dir, statics, baseurl, { 'url' => site_url })
  end

  def render(body, page: ImageSpecPage.new(site, page_url), with: processor)
    with.instance_variable_set(:@page, page)
    process_html(with, body).at('body')
  end

  def img(body, **options)
    render(body, **options).at('img')
  end

  describe Jekyll::Spaceship::ImageProcessor::ImageSize do
    def size_of(bytes, ext)
      image_size.read(write("image.#{ext}", bytes))
    end

    it 'reads PNG' do
      expect(size_of(png_bytes(3, 2), 'png')).to eq([3, 2])
    end

    it 'reads GIF' do
      expect(size_of(gif_bytes(300, 200), 'gif')).to eq([300, 200])
    end

    it 'reads baseline JPEG, skipping other segments and fill bytes' do
      expect(size_of(jpeg_bytes(640, 480), 'jpg')).to eq([640, 480])
    end

    it 'reads progressive JPEG' do
      expect(size_of(jpeg_bytes(1024, 768, sof: 0xC2), 'jpeg')).to eq([1024, 768])
    end

    it 'reads lossy (VP8), lossless (VP8L) and extended (VP8X) WebP' do
      expect(size_of(webp_bytes(400, 300), 'webp')).to eq([400, 300])
      expect(size_of(webp_bytes(4000, 3000, format: :vp8l), 'webp')).to eq([4000, 3000])
      expect(size_of(webp_bytes(70_000, 20_000, format: :vp8x), 'webp')).to eq([70_000, 20_000])
    end

    it 'reads SVG width and height' do
      expect(size_of(svg_bytes('width="120" height="80px"'), 'svg')).to eq([120, 80])
    end

    it 'reads the SVG viewBox without width and height' do
      expect(size_of(svg_bytes('viewBox="0 0 24 12.5"'), 'svg')).to eq([24, 13])
    end

    it 'completes a single SVG dimension from the viewBox' do
      expect(size_of(svg_bytes('width="48" viewBox="0, 0, 24, 12"'), 'svg')).to eq([48, 24])
      expect(size_of(svg_bytes('height="10" viewBox="0 0 30 20"'), 'svg')).to eq([15, 10])
    end

    it 'ignores relative SVG sizes and uses the viewBox' do
      expect(size_of(svg_bytes('width="100%" height="2em" viewBox="0 0 16 9"'), 'svg')).to eq([16, 9])
    end

    it 'is nil for an SVG without a size' do
      expect(size_of(svg_bytes('width="100%"'), 'svg')).to be_nil
    end

    it 'detects the format from the content, not the extension' do
      expect(size_of(png_bytes(5, 7), 'jpg')).to eq([5, 7])
    end

    it 'is nil for unknown, truncated or broken files' do
      expect(size_of('BM not supported', 'bmp')).to be_nil
      expect(size_of(png_bytes(3, 2)[0, 20], 'png')).to be_nil
      expect(size_of("\xFF\xD8\xFF\xE0\x00".b, 'jpg')).to be_nil
      expect(size_of('RIFF....WEBPVP8Z', 'webp')).to be_nil
      expect(size_of('', 'png')).to be_nil
      expect(size_of(png_bytes(0, 2), 'png')).to be_nil
    end

    it 'is nil for broken headers of each format' do
      expect(size_of('GIF89a'.b, 'gif')).to be_nil
      expect(size_of("\xFF\xD8\x00".b, 'jpg')).to be_nil
      expect(size_of("\xFF\xD8\xFF\xC0\x00\x0B\x08".b, 'jpg')).to be_nil
      expect(size_of("\xFF\xD8\xFF\xE0\x00\x01".b, 'jpg')).to be_nil
      expect(size_of(webp_bytes(4, 3)[0, 28], 'webp')).to be_nil
      expect(size_of(webp_bytes(4, 3).sub("\x9D\x01\x2A".b, "\x00\x00\x00".b), 'webp')).to be_nil
      expect(size_of(webp_bytes(4, 3, format: :vp8l).sub("\x2F".b, "\x00".b), 'webp')).to be_nil
      expect(size_of(webp_bytes(4, 3, format: :vp8x)[0, 28], 'webp')).to be_nil
    end

    it 'is nil for a missing file' do
      expect(image_size.read(File.join(dir, 'missing.png'))).to be_nil
    end
  end

  describe '.config' do
    it 'is off by default and opt-in' do
      expect(Jekyll::Spaceship::Config::DEFAULT_CONFIG['processors']).not_to include('image-processor')
    end

    it 'has the documented defaults' do
      expect(described_class.config).to eq(
        'sizes' => true, 'lazy' => true, 'skip_first' => 1, 'exclude' => []
      )
    end

    it 'runs after the emoji and media processors' do
      expect(processor.priority).to be < build_processor(Jekyll::Spaceship::EmojiProcessor).priority
      expect(processor.priority).to be < build_processor(Jekyll::Spaceship::MediaProcessor).priority
    end
  end

  describe 'sizes' do
    before do
      write('assets/photo.png', png_bytes(40, 30))
      write('docs/diagram.svg', svg_bytes('viewBox="0 0 100 50"'))
    end

    it 'sets width and height of a root-relative image' do
      image = img('<img src="/assets/photo.png">')
      expect([image['width'], image['height']]).to eq(%w[40 30])
    end

    it 'resolves relative sources against the page url' do
      expect(img('<img src="diagram.svg">')['width']).to eq('100')
      expect(img('<img src="./../assets/photo.png?v=1#x">')['height']).to eq('30')
    end

    it 'decodes percent-encoded sources' do
      write('assets/my photo.png', png_bytes(8, 4))
      expect(img('<img src="/assets/my%20photo.png">')['width']).to eq('8')
    end

    it "accepts absolute urls on the site's own host" do
      expect(img('<img src="https://Example.com/assets/photo.png">')['width']).to eq('40')
      expect(img('<img src="//example.com/assets/photo.png">')['width']).to eq('40')
    end

    it 'leaves remote images without a size' do
      image = img('<img src="https://cdn.example.org/assets/photo.png">')
      expect(image['width']).to be_nil
      expect(image['height']).to be_nil
    end

    it 'falls back to files of the source directory' do
      write('_private/raw.gif', gif_bytes(6, 3))
      expect(img('<img src="/_private/raw.gif">')['width']).to eq('6')
    end

    it 'never reads files outside the site source' do
      outside = write('../outside-spaceship.png', png_bytes(9, 9))
      expect(img('<img src="/../../outside-spaceship.png">')['width']).to be_nil
    ensure
      File.delete(outside) if outside && File.exist?(outside)
    end

    it 'skips missing files, unknown formats and data uris silently' do
      write('assets/icon.bmp', 'BM')
      body = render('<img src="/assets/none.png"><img src="/assets/icon.bmp"><img src="data:image/png;base64,AAAA"><img>')
      expect(body.css('img').map { |i| i['width'] }).to eq([nil, nil, nil, nil])
    end

    it 'skips sources that are not valid urls' do
      expect(img('<img src="http://[bad">')['width']).to be_nil
      expect(img('<img src="https://example.com">')['width']).to be_nil
    end

    it 'computes the missing height from the aspect ratio' do
      image = img('<img src="/assets/photo.png" width="100">')
      expect([image['width'], image['height']]).to eq(%w[100 75])
    end

    it 'computes the missing width from the aspect ratio' do
      image = img('<img src="/assets/photo.png" height="10">')
      expect([image['width'], image['height']]).to eq(%w[13 10])
    end

    it 'never overrides sizes that are set' do
      image = img('<img src="/assets/photo.png" width="1" height="2">')
      expect([image['width'], image['height']]).to eq(%w[1 2])
      image = img('<img src="/assets/photo.png" width="50%">')
      expect([image['width'], image['height']]).to eq(['50%', nil])
    end

    it 'can be turned off' do
      image = img('<img src="/assets/photo.png">', with: build_processor(described_class, 'sizes' => false))
      expect(image['width']).to be_nil
    end

    context 'with a baseurl' do
      let(:baseurl) { '/blog' }

      it 'strips the baseurl from root-relative sources' do
        expect(img('<img src="/blog/assets/photo.png">')['width']).to eq('40')
        expect(img('<img src="https://example.com/blog/assets/photo.png">')['width']).to eq('40')
      end

      it 'leaves sources outside the baseurl alone' do
        expect(img('<img src="/assets/photo.png">')['width']).to be_nil
      end

      it 'resolves relative sources against the page url' do
        expect(img('<img src="../assets/photo.png">')['width']).to eq('40')
      end
    end

    it 'reads each file once while it is unchanged' do
      allow(image_size).to receive(:read).and_call_original
      2.times { img('<img src="/assets/photo.png">') }
      expect(image_size).to have_received(:read).once

      File.binwrite(File.join(dir, 'assets/photo.png'), png_bytes(4, 3))
      File.utime(Time.now + 5, Time.now + 5, File.join(dir, 'assets/photo.png'))
      expect(img('<img src="/assets/photo.png">')['width']).to eq('4')
    end

    it 'works without a page site, e.g. in a fragment' do
      expect(img('<img src="/assets/photo.png">', page: nil)['width']).to be_nil
    end
  end

  describe 'lazy loading' do
    it 'lazy-loads every image after the first one' do
      images = render('<img src="a.png"><p><img src="b.png"></p><img src="https://x.org/c.png">').css('img')
      expect(images.map { |i| i['loading'] }).to eq([nil, 'lazy', 'lazy'])
      expect(images.map { |i| i['decoding'] }).to eq([nil, 'async', 'async'])
    end

    it 'keeps loading and decoding that are set' do
      images = render('<img src="a.png"><img src="b.png" loading="eager"><img src="c.png" decoding="sync">').css('img')
      expect(images.map { |i| i['loading'] }).to eq([nil, 'eager', 'lazy'])
      expect(images.map { |i| i['decoding'] }).to eq([nil, 'async', 'sync'])
    end

    it 'skips the configured number of images' do
      lazy = build_processor(described_class, 'skip_first' => 0)
      expect(render('<img src="a.png">', with: lazy).at('img')['loading']).to eq('lazy')
      lazy = build_processor(described_class, 'skip_first' => 2)
      images = render('<img src="a.png"><img src="b.png"><img src="c.png">', with: lazy).css('img')
      expect(images.map { |i| i['loading'] }).to eq([nil, nil, 'lazy'])
    end

    it 'can be turned off' do
      images = render('<img src="a.png"><img src="b.png">', with: build_processor(described_class, 'lazy' => false)).css('img')
      expect(images.map { |i| i['loading'] }).to eq([nil, nil])
    end
  end

  describe 'images left alone' do
    before { write('assets/photo.png', png_bytes(40, 30)) }

    it 'skips images in code and pre, and does not count them' do
      body = render('<pre><img src="/assets/photo.png"></pre><code><img src="/assets/photo.png"></code>' \
                    '<img src="/assets/photo.png"><img src="/assets/photo.png">')
      images = body.css('img')
      expect(images[0].attributes.keys).to eq(['src'])
      expect(images[1].attributes.keys).to eq(['src'])
      expect(images[2]['loading']).to be_nil
      expect(images[2]['width']).to eq('40')
      expect(images[3]['loading']).to eq('lazy')
    end

    it 'skips emoji images, and does not count them' do
      emoji = '<img class="emoji" src="https://github.githubassets.com/images/icons/emoji/unicode/1f604.png">'
      images = render("<p>#{emoji}</p><img src=\"/assets/photo.png\"><p>#{emoji}</p>").css('img')
      expect(images[0].attributes.keys).to eq(%w[class src])
      expect(images[1]['loading']).to be_nil
      expect(images[2].attributes.keys).to eq(%w[class src])
    end

    it 'skips images with the configured emoji class' do
      Jekyll::Spaceship::Config.class_variable_set(:@@store, { 'emoji-processor' => { 'css' => { 'class' => 'smiley' } } })
      images = render('<img src="a.png"><img class="smiley" src="b.png">').css('img')
      expect(images[1]['loading']).to be_nil
    end

    it 'skips excluded images, which still count as images on the page' do
      excluding = build_processor(described_class, 'exclude' => ['.hero', 'figure.raw'])
      body = render('<img class="hero" src="/assets/photo.png"><figure class="raw"><img src="/assets/photo.png"></figure>' \
                    '<img src="/assets/photo.png">', with: excluding)
      images = body.css('img')
      expect(images[0].attributes.keys).to eq(%w[class src])
      expect(images[1].attributes.keys).to eq(%w[src])
      expect(images[2]['loading']).to eq('lazy')
    end

    it 'sets no size on an image in a picture, whose sources may differ, nor touches the sources' do
      body = render('<img src="a.png"><picture><source srcset="/assets/photo.png" media="(min-width: 1px)">' \
                    '<img src="/assets/photo.png"></picture>')
      expect(body.at('source').attributes.keys).to eq(%w[srcset media])
      expect(body.at('picture img')['width']).to be_nil
      expect(body.at('picture img')['loading']).to eq('lazy')
    end
  end

  describe 'pages without images' do
    it 'are not parsed' do
      expect(processor.html_may_apply?('<p>text</p>')).to be(false)
      expect(processor.html_may_apply?('<p><IMG src="a.png"></p>')).to be(true)
    end

    it 'are not changed' do
      html = html_page('<p>text</p>')
      expect(processor.on_handle_html(html)).to equal(html)
    end
  end

  describe '#cache_dependency' do
    let(:page) { ImageSpecPage.new(site, '/index.html') }

    before do
      write('assets/photo.png', png_bytes(40, 30))
      processor.instance_variable_set(:@page, page)
    end

    it 'changes when an image of the site changes' do
      before = processor.cache_dependency(page, :post_render)
      File.binwrite(File.join(dir, 'assets/photo.png'), png_bytes(4, 3))
      expect(processor.cache_dependency(ImageSpecPage.new(site, '/index.html'), :post_render)).not_to eq(before)
    end

    it 'ignores other files' do
      before = processor.cache_dependency(page, :post_render)
      write('assets/notes.txt', 'x')
      expect(processor.cache_dependency(ImageSpecPage.new(site, '/index.html'), :post_render)).to eq(before)
    end

    it 'is nil for the markdown stage and when sizes are off' do
      expect(processor.cache_dependency(page, :pre_render)).to be_nil
      off = build_processor(described_class, 'sizes' => false)
      expect(off.cache_dependency(page, :post_render)).to be_nil
    end
  end
end
