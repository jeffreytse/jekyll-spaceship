# frozen_string_literal: true

require 'set'
require 'digest'
require 'addressable/uri'

module Jekyll::Spaceship
  # Sets width and height of local images, read from the image files, so
  # the page doesn't shift while images load; lazy-loads every image after
  # the first ones. Opt-in: add 'image-processor' to the jekyll-spaceship
  # processors list. Nothing is requested over the network.
  class ImageProcessor < Processor
    # after the processors that add images (emoji, media)
    priority :low

    def self.config
      {
        # set width and height of local images
        'sizes' => true,
        # loading="lazy" and decoding="async"
        'lazy' => true,
        # images at the top of the page that are loaded right away
        'skip_first' => 1,
        # fetchpriority="high" on the first image that loads right away
        'fetchpriority' => false,
        # CSS selectors of images, or of elements holding images, to leave alone
        'exclude' => []
      }
    end

    def self.normalize_config(config)
      config['exclude'] = Array(config['exclude']).map(&:to_s).reject { |s| s.strip.empty? }
      config['skip_first'] = config['skip_first'].to_i
      config
    end

    # `http://host/path`, `https://...` and protocol-relative `//host/path`
    ABSOLUTE = %r{\A(?:https?:)?//([^/?#]*)(.*)\z}im.freeze
    # any other scheme (data:, blob:, ...)
    SCHEME = /\A[a-z][a-z\d+\-.]*:/i.freeze
    SKIPPED_ANCESTORS = %w(pre code).freeze
    # the mark of media players and facades (MediaProcessor::MARK), whose
    # images the media processor manages
    MEDIA = 'data-spaceship-media'
    EXTENSIONS = %w(.png .gif .jpg .jpeg .jpe .jfif .webp .svg).freeze

    # size per file, path and modification time; nil for files without one
    @@sizes = {}

    def html_may_apply?(html)
      html.match?(/<img/i)
    end

    def on_handle_html_document(doc)
      body = Html.body(doc)
      return if body.nil?

      excluded = excluded_images(body)
      emoji = emoji_class
      count = 0
      prioritized = !config['fetchpriority']
      body.css('img').each do |img|
        next if skipped?(img, emoji)

        count += 1
        next if excluded.include?(img.pointer_id)

        set_size(img) if config['sizes'] && img.parent&.name != 'picture'
        eager = count <= config['skip_first']
        lazy_load(img) if config['lazy'] && !eager
        prioritized = prioritize(img) if eager && !prioritized
      end
    end

    # Part of the cache key of processed pages and feed entries
    # (Feed::Content): results are reused only while the images of the
    # site are unchanged.
    def cache_dependency(page, event)
      return unless config['sizes'] && %w[post_render feed].include?(event.to_s)

      site = page.respond_to?(:site) && page.site
      return unless site.respond_to?(:static_files) && site.static_files

      memo = @dependency
      return memo.last if memo && memo.first.equal?(site.static_files)

      files = published_files(site).select { |file| EXTENSIONS.include?(File.extname(file.path).downcase) }
      parts = files.map { |file| [file.path, *signature(file.path)].join(':') }.uniq.sort
      digest = Digest::SHA256.hexdigest(parts.join("\0"))
      @dependency = [site.static_files, digest]
      digest
    end

    # The size of an image file as [width, height], nil when unknown.
    def self.dimensions(file)
      key = ['image-size', file, *signature(file)].join(':')
      return @@sizes[key] if @@sizes.key?(key)

      @@sizes[key] = Cache.fetch(key) { ImageSize.read(file) }
    end

    def self.signature(file)
      stat = File.stat(file)
      [stat.mtime.to_f, stat.size]
    rescue SystemCallError
      []
    end

    private

    def signature(file)
      self.class.signature(file)
    end

    # Images in code, emoji and the images of media players and facades
    # are neither changed nor counted.
    def skipped?(img, emoji)
      return true if emoji && img.classes.include?(emoji)

      img.key?(MEDIA) || img.ancestors.any? do |node|
        SKIPPED_ANCESTORS.include?(node.name) || (node.respond_to?(:key?) && node.key?(MEDIA))
      end
    end

    def set_size(img)
      width = img['width']
      height = img['height']
      return if width && height
      return unless [width, height].compact.all? { |value| positive?(value) }

      file = local_file(img['src'])
      size = file && self.class.dimensions(file)
      return if size.nil?

      add_dependency(file)

      natural_width, natural_height = size
      if width
        height = (width.to_f * natural_height / natural_width).round
      elsif height
        width = (height.to_f * natural_width / natural_height).round
      else
        width, height = size
      end
      img['width'] = width.to_s
      img['height'] = height.to_s
      self.handled = true
    end

    def positive?(value)
      value.strip.match?(/\A\d+(\.\d+)?\z/) && value.to_f.positive?
    end

    # Lets an incremental build render the page again when the image
    # changes.
    def add_dependency(file)
      site = page.site
      regenerator = site.respond_to?(:regenerator) && site.regenerator
      return unless regenerator && page.respond_to?(:path) && page.path
      return if regenerator.respond_to?(:disabled?) && regenerator.disabled?

      regenerator.add_dependency(site.in_source_dir(page.path), file)
    end

    # fetchpriority="high" on an image loading right away, unless it has
    # one; true once an image has a fetchpriority.
    def prioritize(img)
      return false if img['loading'].to_s.casecmp?('lazy')
      return true if img.key?('fetchpriority')

      img['fetchpriority'] = 'high'
      self.handled = true
    end

    def lazy_load(img)
      { 'loading' => 'lazy', 'decoding' => 'async' }.each do |name, value|
        next if img.key?(name)

        img[name] = value
        self.handled = true
      end
    end

    def excluded_images(body)
      ids = Set.new
      config['exclude'].each do |selector|
        body.css(selector).each do |node|
          ids << node.pointer_id
          node.css('img').each { |img| ids << img.pointer_id }
        end
      end
      ids
    end

    def emoji_class
      emoji = Config.store('emoji-processor', nil)
      css = emoji.is_a?(Hash) && emoji['css'].is_a?(Hash) ? emoji['css']['class'] : nil
      (css || 'emoji').to_s.split.first
    end

    # The file of the site an image source points to, nil for images that
    # are not part of the site. Only files the site publishes count, found
    # by their url as the web server does: case-sensitively, never files
    # in _ directories or excluded ones.
    def local_file(src)
      site = page.respond_to?(:site) && page.site
      return if src.nil? || !site.respond_to?(:static_files)

      path = site_path(src.strip, site)
      return if path.nil?

      file = static_file(site, path)
      file if file && File.file?(file)
    end

    # The path of the source within the site (baseurl removed), decoded.
    def site_path(src, site)
      link = src.split(/[?#]/, 2).first.to_s
      if (match = ABSOLUTE.match(link))
        host = ABSOLUTE.match(site.config['url'].to_s)&.[](1)
        return unless host && strip_port(match[1]).casecmp?(strip_port(host))

        link = match[2]
      elsif SCHEME.match?(link)
        return
      end
      return if link.empty?

      baseurl = site.baseurl.to_s.chomp('/')
      baseurl = "/#{baseurl}" unless baseurl.empty? || baseurl.start_with?('/')
      unless link.start_with?('/')
        # a relative source is relative to the page as served
        page_url = page.respond_to?(:url) ? page.url.to_s : '/'
        link = Addressable::URI.join("http://site#{baseurl}#{page_url}", link).path
      end
      path = Addressable::URI.join('http://site/', link).path
      unless baseurl.empty?
        return unless path.start_with?("#{baseurl}/")

        path = path.delete_prefix(baseurl)
      end
      Addressable::URI.unencode(path).to_s.dup.force_encoding(Encoding::UTF_8)
    rescue Addressable::URI::InvalidURIError
      nil
    end

    def strip_port(host)
      host.sub(/:\d*\z/, '')
    end

    def static_file(site, path)
      files = site.static_files
      return if files.nil?

      unless @static_index && @static_index.first.equal?(files)
        index = {}
        published_files(site).each { |file| index[file.url] ||= file.path }
        @static_index = [files, index]
      end
      @static_index.last[path]
    end

    # The static files the site writes, those of collections included
    # (Jekyll 3 keeps them out of site.static_files).
    def published_files(site)
      files = site.static_files.to_a
      collections = site.respond_to?(:collections) && site.collections
      if collections.respond_to?(:each_value)
        collections.each_value do |collection|
          files += collection.files.to_a if collection.respond_to?(:files)
        end
      end
      files.select { |file| !file.respond_to?(:write?) || file.write? }
    end

    # Reads the pixel size of PNG, GIF, JPEG, WebP and SVG files from their
    # headers.
    module ImageSize
      PNG = "\x89PNG\r\n\x1A\n".b
      HEAD = 64 * 1024
      # SOF markers: frame headers holding the size; C4 (DHT), C8 (JPG)
      # and CC (DAC) are other segments in the same range
      SOF = ((0xC0..0xCF).to_a - [0xC4, 0xC8, 0xCC]).freeze
      # markers without a length
      STANDALONE = ([0x01] + (0xD0..0xD9).to_a).freeze
      APP1 = 0xE1
      EXIF = "Exif\0\0".b
      ORIENTATION = 0x0112
      # Exif orientations that turn the image by 90 degrees: the displayed
      # width is the stored height
      TRANSPOSED = (5..8).freeze
      # comments, CDATA sections, processing instructions (<?xml ...?>)
      # and doctypes, with an internal subset, which may contain "<svg";
      # cut off ones end the text
      SVG_PROLOG = /<!--.*?(?:-->|\z)|<!\[CDATA\[.*?(?:\]\]>|\z)|<\?.*?(?:\?>|\z)|<!DOCTYPE(?:[^\[>]|\[.*?(?:\]|\z))*(?:>|\z)/mi.freeze

      # [width, height], or nil for unknown formats and broken files
      def self.read(file)
        File.open(file, 'rb') do |io|
          head = io.read(32).to_s
          size = if head.start_with?(PNG) then png(head)
                 elsif head.start_with?('GIF87a', 'GIF89a') then gif(head)
                 elsif head.start_with?("\xFF\xD8".b) then jpeg(io)
                 elsif head.start_with?('RIFF') && head[8, 4] == 'WEBP' then webp(head)
                 else svg(head + io.read(HEAD).to_s)
                 end
          valid(size)
        end
      rescue SystemCallError, IOError
        nil
      end

      def self.valid(size)
        size if size && size.all? { |value| value.is_a?(Integer) && value.positive? }
      end

      def self.png(head)
        return unless head.bytesize >= 24 && head[12, 4] == 'IHDR'

        head[16, 8].unpack('NN')
      end

      def self.gif(head)
        return unless head.bytesize >= 10

        head[6, 4].unpack('vv')
      end

      def self.jpeg(io)
        io.seek(2)
        orientation = nil
        loop do
          byte = io.readbyte
          return unless byte == 0xFF

          marker = io.readbyte
          marker = io.readbyte while marker == 0xFF # fill bytes
          next if STANDALONE.include?(marker)

          length = io.read(2)&.unpack1('n')
          return if length.nil? || length < 2

          if SOF.include?(marker)
            data = io.read(5)
            return if data.nil? || data.bytesize < 5

            height, width = data[1, 4].unpack('nn')
            return TRANSPOSED.include?(orientation) ? [height, width] : [width, height]
          end
          if marker == APP1 && orientation.nil?
            data = io.read(length - 2).to_s
            orientation = exif_orientation(data) if data.start_with?(EXIF)
          else
            io.seek(length - 2, IO::SEEK_CUR)
          end
        end
      rescue EOFError
        nil
      end

      # The Orientation tag of IFD0 in an Exif APP1 segment, nil when it is
      # missing or the data is malformed.
      def self.exif_orientation(data)
        tiff = data.byteslice(EXIF.bytesize..).to_s
        short, long = case tiff.byteslice(0, 2)
                      when 'II' then %w[v V]
                      when 'MM' then %w[n N]
                      else return
                      end
        return unless tiff.bytesize >= 8 && tiff.byteslice(2, 2).unpack1(short) == 42

        ifd = tiff.byteslice(4, 4).unpack1(long)
        count = tiff.byteslice(ifd, 2)&.unpack1(short)
        return if count.nil?

        count.times do |index|
          entry = tiff.byteslice(ifd + 2 + (index * 12), 12)
          return if entry.nil? || entry.bytesize < 12

          tag, type = entry.unpack("#{short}#{short}")
          next unless tag == ORIENTATION

          # a SHORT value, in the first two bytes of the value field
          return type == 3 ? entry.byteslice(8, 2).unpack1(short) : nil
        end
        nil
      rescue StandardError
        nil
      end

      def self.webp(head)
        case head[12, 4]
        when 'VP8 '
          return unless head.bytesize >= 30 && head[23, 3] == "\x9D\x01\x2A".b

          width, height = head[26, 4].unpack('vv')
          [width & 0x3FFF, height & 0x3FFF]
        when 'VP8L'
          return unless head.bytesize >= 25 && head.getbyte(20) == 0x2F

          bits = head[21, 4].unpack1('V')
          [(bits & 0x3FFF) + 1, ((bits >> 14) & 0x3FFF) + 1]
        when 'VP8X'
          return unless head.bytesize >= 30

          width = head[24, 3].unpack('C3')
          height = head[27, 3].unpack('C3')
          [uint24(width) + 1, uint24(height) + 1]
        end
      end

      def self.uint24(bytes)
        bytes[0] | (bytes[1] << 8) | (bytes[2] << 16)
      end

      def self.svg(text)
        text = text.dup.force_encoding(Encoding::UTF_8).scrub.gsub(SVG_PROLOG, '')
        tag = text[/<svg\b[^>]*>/m]
        return if tag.nil?

        width = length(attribute(tag, 'width'))
        height = length(attribute(tag, 'height'))
        box = attribute(tag, 'viewBox').to_s.split(/[\s,]+/).map { |v| Float(v, exception: false) }
        box = box.length == 4 && box.all? && box[2].positive? && box[3].positive? ? box[2, 2] : nil

        if width && height then [width, height]
        elsif box && width then [width, width * box[1] / box[0]]
        elsif box && height then [height * box[0] / box[1], height]
        elsif box then box
        else return
        end.map(&:round)
      end

      def self.attribute(tag, name)
        tag[/\s#{name}\s*=\s*(["'])(.*?)\1/m, 2]
      end

      # Absolute lengths in pixels; relative lengths (%, em) are unknown.
      def self.length(value)
        match = value.to_s.strip.match(/\A(\d+(?:\.\d+)?|\.\d+)(px)?\z/)
        match && match[1].to_f
      end
    end
  end
end
