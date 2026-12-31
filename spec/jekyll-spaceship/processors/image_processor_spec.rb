# frozen_string_literal: true

require 'tmpdir'
require 'fileutils'

# #159: width and height of local images, and lazy loading
RSpec.describe Jekyll::Spaceship::ImageProcessor do

  ImageSpecSite = Struct.new(:source, :static_files, :baseurl, :config, :regenerator) do
    def in_source_dir(*paths)
      File.expand_path(File.join(*paths), source)
    end
  end
  ImageSpecStatic = Struct.new(:url, :path)
  ImageSpecPage = Struct.new(:site, :url, :path)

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

    it 'ignores SVG sizes in units other than px, and uses the viewBox' do
      expect(size_of(svg_bytes('width="7cm" height="3cm"'), 'svg')).to be_nil
      expect(size_of(svg_bytes('width="1in" height="20mm" viewBox="0 0 40 20"'), 'svg')).to eq([40, 20])
      expect(size_of(svg_bytes('width="7cm" height="35" viewBox="0 0 40 20"'), 'svg')).to eq([70, 35])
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

    # A JPEG with an Exif APP1 segment holding the given IFD0 entries
    # ([tag, type, count, value bytes]) in the given byte order.
    def exif_jpeg(width, height, entries: nil, orientation: 1, order: 'MM', tiff: nil)
      short, long = order == 'II' ? %w[v V] : %w[n N]
      entries ||= [[0x0112, 3, 1, [orientation].pack(short) + "\0\0".b]]
      tiff ||= order.b + [42, 8].pack("#{short}#{long}") + [entries.length].pack(short) +
               entries.map { |tag, type, count, value| [tag, type, count].pack("#{short}#{short}#{long}") + value }.join +
               [0].pack(long)
      app1 = "Exif\0\0".b + tiff
      jpeg = jpeg_bytes(width, height)
      jpeg.byteslice(0, 2) + "\xFF\xE1".b + [app1.bytesize + 2].pack('n') + app1 + jpeg.byteslice(2..)
    end

    it 'swaps the JPEG size for Exif orientations that rotate by 90 degrees' do
      (5..8).each do |orientation|
        expect(size_of(exif_jpeg(200, 100, orientation: orientation), 'jpg')).to eq([100, 200])
        expect(size_of(exif_jpeg(200, 100, orientation: orientation, order: 'II'), 'jpg')).to eq([100, 200])
      end
    end

    it 'keeps the JPEG size for Exif orientations that do not rotate by 90 degrees' do
      [1, 2, 3, 4, 0, 9].each do |orientation|
        expect(size_of(exif_jpeg(200, 100, orientation: orientation), 'jpg')).to eq([200, 100])
      end
    end

    it 'finds the orientation among other Exif entries' do
      entries = [[0x010F, 2, 4, 'Cam'.b + "\0".b], [0x0112, 3, 1, "\x00\x06\x00\x00".b]]
      expect(size_of(exif_jpeg(200, 100, entries: entries), 'jpg')).to eq([100, 200])
    end

    it 'keeps the JPEG size for malformed Exif data' do
      broken = [
        'XX'.b + "\x00\x2A\x00\x00\x00\x08".b,                           # unknown byte order
        'MM'.b + "\x00\x2B\x00\x00\x00\x08".b,                           # wrong magic number
        'MM'.b + "\x00\x2A\xFF\xFF\xFF\xF0".b,                           # IFD offset past the end
        'MM'.b + "\x00\x2A\x00\x00\x00\x08\x01\x00\x01\x12\x00".b,  # truncated entries
        'MM'.b + "\x00\x2A".b,                                         # truncated header
        ''.b
      ]
      broken.each do |tiff|
        expect(size_of(exif_jpeg(200, 100, tiff: tiff), 'jpg')).to eq([200, 100])
      end
      # orientation of another type than SHORT
      entries = [[0x0112, 4, 1, "\x00\x00\x00\x06".b]]
      expect(size_of(exif_jpeg(200, 100, entries: entries), 'jpg')).to eq([200, 100])
    end

    it 'ignores APP1 segments that are not Exif' do
      xmp = "http://ns.adobe.com/xap/1.0/\0<x:xmpmeta tiff:Orientation='6'/>".b
      jpeg = jpeg_bytes(200, 100)
      jpeg = jpeg.byteslice(0, 2) + "\xFF\xE1".b + [xmp.bytesize + 2].pack('n') + xmp + jpeg.byteslice(2..)
      expect(size_of(jpeg, 'jpg')).to eq([200, 100])
    end

    it 'ignores svg elements in comments and CDATA sections' do
      svg = %(<?xml version="1.0"?>\n<!-- <svg width="1" height="1"> -->\n) +
            %(<svg xmlns="http://www.w3.org/2000/svg" width="70" height="35"><![CDATA[<svg width="2">]]></svg>)
      expect(size_of(svg, 'svg')).to eq([70, 35])
      svg = %(<![CDATA[ <svg width="2" height="2"> ]]><svg width="70" height="35"/>)
      expect(size_of(svg, 'svg')).to eq([70, 35])
    end

    it 'skips the XML declaration and a doctype with an internal subset' do
      svg = %(<?xml version="1.0" encoding="UTF-8"?>\n<?xml-stylesheet href="<svg width='3'>"?>\n) +
            %(<!DOCTYPE svg PUBLIC "-//W3C//DTD SVG 1.1//EN" "http://www.w3.org/Graphics/SVG/1.1/DTD/svg11.dtd" ) +
            %([\n  <!ENTITY icon "<svg width='4' height='4'>">\n]>\n<svg width="70" height="35"/>)
      expect(size_of(svg, 'svg')).to eq([70, 35])
    end

    it 'is nil for an SVG whose only svg element is in an unclosed comment' do
      expect(size_of('<!-- <svg width="1" height="1">', 'svg')).to be_nil
    end
  end

  describe '.config' do
    it 'is off by default and opt-in' do
      expect(Jekyll::Spaceship::Config::DEFAULT_CONFIG['processors']).not_to include('image-processor')
    end

    it 'has the documented defaults' do
      expect(described_class.config).to eq(
        'sizes' => true, 'lazy' => true, 'skip_first' => 1, 'fetchpriority' => false, 'exclude' => []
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

    it 'sizes only files the site publishes' do
      write('_private/raw.gif', gif_bytes(6, 3))
      expect(img('<img src="/_private/raw.gif">')['width']).to be_nil
    end

    it 'matches paths case-sensitively, as the web server does' do
      expect(img('<img src="/ASSETS/PHOTO.PNG">')['width']).to be_nil
      expect(img('<img src="/assets/Photo.png">')['width']).to be_nil
    end

    it 'never reads files outside the site source' do
      outside = write('../outside-spaceship.png', png_bytes(9, 9))
      expect(img('<img src="/../../outside-spaceship.png">')['width']).to be_nil
      expect(img('<img src="/%2e%2e/%2e%2e/outside-spaceship.png">')['width']).to be_nil
      expect(img('<img src="/assets/..%2f..%2f..%2foutside-spaceship.png">')['width']).to be_nil
      expect(img('<img src="../../../../outside-spaceship.png">')['width']).to be_nil
      expect(img('<img src="/../../../../../../etc/passwd">')['width']).to be_nil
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

    it 'invents no size from a width or height that is not positive' do
      ['width="0"', 'height="0"', 'width="0.0"', 'width="-5"', 'height="abc"', 'width=""'].each do |attribute|
        image = img(%(<img src="/assets/photo.png" #{attribute}>))
        expect([image['width'], image['height']].compact.length).to eq(1), attribute
      end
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

    describe 'incremental builds' do
      let(:regenerator) { double('regenerator', disabled?: false, add_dependency: nil) }

      def page_with(regenerator)
        ImageSpecPage.new(site.tap { |s| s.regenerator = regenerator }, page_url, 'docs/guide.md')
      end

      it 'makes the page depend on the image files it was sized from' do
        img('<img src="/assets/photo.png"><img src="https://cdn.example.org/a.png">', page: page_with(regenerator))
        expect(regenerator).to have_received(:add_dependency)
          .with(File.join(dir, 'docs/guide.md'), File.join(dir, 'assets/photo.png')).once
      end

      it 'adds no dependency when the regenerator is disabled or missing' do
        allow(regenerator).to receive(:disabled?).and_return(true)
        img('<img src="/assets/photo.png">', page: page_with(regenerator))
        expect(regenerator).not_to have_received(:add_dependency)
        expect(img('<img src="/assets/photo.png">', page: page_with(nil))['width']).to eq('40')
        expect(img('<img src="/assets/photo.png">', page: ImageSpecPage.new(site, page_url))['width']).to eq('40')
      end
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

  describe 'fetchpriority' do
    let(:config) { { 'fetchpriority' => true } }

    def priorities(body, with: processor)
      render(body, with: with).css('img').map { |i| i['fetchpriority'] }
    end

    it 'is off by default' do
      expect(priorities('<img src="a.png"><img src="b.png">', with: build_processor(described_class))).to eq([nil, nil])
    end

    it 'marks the first image, which loads right away, as high priority' do
      expect(priorities('<img src="a.png"><img src="b.png"><img src="c.png">')).to eq(['high', nil, nil])
      eager = build_processor(described_class, 'fetchpriority' => true, 'skip_first' => 2)
      expect(priorities('<img src="a.png"><img src="b.png"><img src="c.png">', with: eager)).to eq(['high', nil, nil])
    end

    it 'keeps a fetchpriority that is set, and gives none to another image' do
      expect(priorities('<img src="a.png" fetchpriority="low"><img src="b.png">')).to eq(['low', nil])
    end

    it 'marks no image when none loads right away' do
      none = build_processor(described_class, 'fetchpriority' => true, 'skip_first' => 0)
      expect(priorities('<img src="a.png"><img src="b.png">', with: none)).to eq([nil, nil])
    end

    it 'marks the first image that is not excluded among those loading right away' do
      logo = build_processor(described_class, 'fetchpriority' => true, 'skip_first' => 2, 'exclude' => ['.logo'])
      expect(priorities('<img class="logo" src="logo.png"><img src="hero.png"><img src="c.png">', with: logo))
        .to eq([nil, 'high', nil])
    end
  end

  describe 'media facades' do
    let(:config) { { 'fetchpriority' => true } }
    let(:facade) do
      '<button type="button" data-spaceship-media="https://youtu.be/x" data-spaceship-facade="">' \
        '<img src="https://i.ytimg.com/vi/x/hqdefault.jpg" alt="Video"></button>'
    end

    it 'leaves the facade thumbnail alone, and does not count it' do
      images = render("#{facade}<img src=\"a.png\"><img src=\"b.png\">").css('img')
      expect(images[0].attributes.keys).to eq(%w[src alt])
      expect(images[1].to_h.values_at('loading', 'fetchpriority')).to eq([nil, 'high'])
      expect(images[2]['loading']).to eq('lazy')
    end

    it 'leaves images marked as media alone' do
      images = render('<img src="a.png"><img src="b.png" data-spaceship-media="b.png">').css('img')
      expect(images[1].attributes.keys).to eq(%w[src data-spaceship-media])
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
