# frozen_string_literal: true

require 'digest'

module Jekyll::Spaceship
  module Artwork
    # Renders the artworks of each page of the target collections while
    # `artwork-processor` is in the processors list, and sets
    # `page.artwork.<name>` ({ url, width, height, alt, type }), before
    # pages are rendered. The lowest priority: after other generators.
    class Generator < Jekyll::Generator
      safe true
      priority :lowest

      # a Markdown or HTML image in the content
      CONTENT_IMAGE = /!\[[^\]]*\][(\[]|<img\b/i.freeze
      TYPES = { '.png' => PNG, '.jpg' => JPEG, '.jpeg' => JPEG, '.webp' => WEBP,
                '.gif' => 'image/gif', '.svg' => SVG }.freeze
      # the collection name of the site's pages
      PAGES = 'pages'
      # front matter a template gets as `page`: not the content
      HIDDEN = %w[content output excerpt artwork].freeze
      DESCRIPTION = 160
      # the logo's size limit
      LOGO_BYTES = 512 * 1024

      def generate(site)
        processor = Artwork.processor
        return if processor.nil?

        @site = site
        @processor = processor
        @settings = processor.config
        @styles = Styles.new(site, Artwork.logger)
        @fonts = Fonts.new(site, @settings['fonts'])
        warn_fonts_dir
        @renderer = Renderer.new(@settings, Artwork.logger, @fonts)
        @language = Locale.language(site.config)
        @logo = logo
        @templates = {}
        @site_text = nil
        @alt_templates = {}
        jobs = documents.flat_map { |doc| jobs(doc) }
        images = @renderer.images(jobs.filter_map { |job| job[:image] })
        finish(jobs, images)
        @renderer.finish
      end

      private

      # The pages of the artworks' collections, `pages` being the site's
      # HTML pages, as the site reads them (drafts, future and unpublished
      # pages as it is told to); pages of a paginator are left out
      def documents
        names = @settings['artworks'].keys.flat_map { |name| collections(name) }.uniq
        docs = @site.collections.values_at(*(names - [PAGES])).compact.flat_map(&:docs)
        docs += @site.pages.select { |page| html?(page) } if names.include?(PAGES)
        docs.select { |doc| Manager.page_uses?(doc, @processor) && doc.data['artwork'] != false && listed?(doc) }
      end

      def html?(page)
        page.respond_to?(:output_ext) && page.output_ext == '.html'
      end

      def listed?(doc)
        # future and unpublished pages are the site's to leave out (--future,
        # --unpublished): those it reads get artworks
        data = doc.data
        return false if doc.respond_to?(:pager) && doc.pager
        return false if data['paginate'] || (data['pagination'].is_a?(Hash) && data['pagination']['enabled'])

        return false if doc.class.name.to_s.match?(/Paginat|Pager|Autopage|ConfigPage/)

        # a page listing posts with a paginator
        label(doc) != PAGES || !doc.content.to_s.include?('paginator.')
      end

      def label(doc)
        doc.respond_to?(:collection) && doc.collection ? doc.collection.label : PAGES
      end

      def collections(name)
        @settings['artworks'][name]['collections'] || @settings['collections']
      end

      # The site's title and description
      def site_text
        @site_text ||= { 'title' => plain(@site.config['title'] || @site.config['name']),
                         'description' => plain(@site.config['description']) }.compact
      end

      # The artwork's alt text: its `alt` template, else the title and the
      # site's title
      def alt(doc, spec, title)
        site = site_text['title']
        return site ? "#{title} – #{site}" : title if spec['alt'].nil?

        data = doc.data
        context = { 'title' => title, 'site' => site_text, 'page' => front_matter(data), 'collection' => label(doc),
                    'date_text' => Locale.date(data['date'], @settings['date_format'], @language),
                    'author' => author(data['author']), 'description' => description(data['description']) }
        @alt_templates[spec['alt']] ||= Liquid::Template.parse(spec['alt'], error_mode: :strict)
        text = plain(@alt_templates[spec['alt']].render!(context, filters: [Jekyll::Filters], registers: { site: @site }))
        text || title
      rescue StandardError => e
        warn_once([:alt, spec['alt']], "artwork: alt #{spec['alt'].inspect}: #{e.message}: the title is used")
        title
      end

      # The page's artworks to make, as jobs: front matter can leave one
      # out (`card: false`) or give its own file (`card: /img/card.png`)
      def jobs(doc)
        front = doc.data['artwork'].is_a?(Hash) ? doc.data['artwork'] : {}
        title = title(doc)
        rule = Look.rule(@settings['rules'], doc, label(doc))
        @settings['artworks'].filter_map do |name, spec|
          next if front[name] == false || !collections(name).include?(label(doc))

          if front[name].is_a?(String)
            { doc: doc, name: name, entry: own_file(front[name], spec, alt(doc, spec, title)) }
          elsif !(spec['skip_if_image'] && image?(doc))
            job(doc, name, spec, title, rule, front)
          end
        end
      end

      def own_file(url, spec, alt)
        type = TYPES[File.extname(url.split(/[?#]/).first.to_s).downcase]
        { 'url' => url, 'type' => type, 'alt' => alt, 'seo' => spec['seo'] || nil }.compact
      end

      def image?(doc)
        !page_image(doc).nil? || doc.content.to_s.match?(CONTENT_IMAGE)
      end

      # The page's front matter image, or nil
      def page_image(doc)
        image = doc.data['image']
        image = image['path'] || image.values.find { |v| v.is_a?(String) } if image.is_a?(Hash)
        image.is_a?(String) && !image.strip.empty? ? image : nil
      end

      # The SVG of an artwork and where its image is to be made, or nil
      def job(doc, name, spec, title, rule, front)
        look = look(doc, name, spec, rule, front)
        template = template(name, spec, look['style'])
        return if template.nil?

        svg = svg(doc, name, spec, template, title, look)
        return if svg.nil?

        warn_missing_fonts(title, spec)
        { doc: doc, name: name, spec: spec, alt: alt(doc, spec, title), image: [svg, spec, digest(name, svg, spec)] }
      end

      def digest(name, svg, spec)
        # an image also depends on the converter and its fonts
        raster = spec['format'] == 'svg' ? [] : [@fonts.digest, *@renderer.signature(spec['format'])]
        Digest::SHA256.hexdigest([name, svg, spec['width'], spec['height'], spec['format'], *raster].join("\0"))
      end

      # style, color, palette, font_family and the style's defaults
      def look(doc, name, spec, rule, front)
        layers = Look.layers(@settings, spec, rule, front, name)
        layers = layers.each_with_index.map { |layer, index| checked(layer, doc, index >= 3) }
        style = layers.reverse.map { |layer| layer['style'] }.compact.first || Styles::DEFAULT
        unless @styles.known?(style)
          warn_once([:style, style], "artwork: style #{style.inspect} is neither built in nor a folder of " \
                                     "#{Styles::SITE_DIR}/: #{Styles::DEFAULT} is used")
          style = Styles::DEFAULT
        end
        defaults = @styles.settings(style)
        look = Look.settings(layers, defaults).merge('style' => style, 'settings' => defaults)
        look['font_family'] ||= ArtworkProcessor::FONT
        look
      end

      # A layer of settings with bad front matter values dropped, with a
      # warning naming the page
      def checked(layer, doc, front)
        return layer unless front

        layer.reject do |key, value|
          valid = case key
                  when 'style' then value.is_a?(String) && value.match?(Styles::NAME)
                  when 'color' then Look.color?(value)
                  when 'palette' then value.is_a?(Hash) && value.values.all? { |v| Color.hex?(v) }
                  else value.is_a?(String)
                  end
          unless valid
            warn_once([:front, doc.object_id, key], "artwork: #{Look.relative_path(doc)}: artwork.#{key} can't be " \
                                                    "#{value.inspect}: it is ignored")
          end
          !valid
        end
      end

      # The parsed template of an artwork in a style: its own `template`
      # wins; one that can't be read or parsed is left out, with a warning
      def template(name, spec, style)
        key = spec['template'] ? [:file, name] : [style, name]
        return @templates[key] if @templates.key?(key)

        @templates[key] = begin
          source = spec['template'] ? Templates.source(@site, spec) : @styles.source(style, name)
          raise Errno::ENOENT, name if source.nil?

          Templates.parse(source)
        rescue SystemCallError
          Artwork.logger.warn "artworks.#{name}: no template file #{spec['template']} in the site: the artwork is skipped"
          nil
        rescue Liquid::Error => e
          Artwork.logger.warn "artworks.#{name}: template #{spec['template']}: #{e.message}: the artwork is skipped"
          nil
        end
      end

      # Each page's artworks, in order, with their images; files over an
      # artwork's max_bytes are warned of, once
      def finish(jobs, images)
        @sizes = Hash.new { |hash, key| hash[key] = [] }
        index = 0
        jobs.group_by { |job| job[:doc] }.each do |doc, list|
          doc.data['artwork'] = list.each_with_object({}) do |job, result|
            if job[:entry]
              result[job[:name]] = job[:entry]
            else
              result[job[:name]] = entry(job, *images[index])
              index += 1
            end
          end
        end
        warn_sizes
      end

      def warn_sizes
        @sizes.each do |name, files|
          limit = @settings['artworks'][name]['max_bytes']
          over = limit ? files.uniq.select { |size, _| size > limit } : []
          next if over.empty?

          size, path = over.max_by(&:first)
          warn_once([:max_bytes, name], "artworks.#{name}: #{over.size} file(s) over max_bytes (#{limit} bytes), the " \
                                        "largest #{path} (#{size} bytes): try `format: jpeg` or a simpler style")
        end
      end

      def entry(job, data, type)
        spec = job[:spec]
        file = "#{Digest::SHA256.hexdigest(data)[0, 16]}.#{EXTENSIONS[type]}"
        path = File.join(@settings['output_dir'], job[:name], file)
        Artwork.files[path] = data
        @sizes[job[:name]] << [type == SVG ? DataUri.expanded_size(data) : data.bytesize, path]
        { 'url' => "/#{path}", 'width' => spec['width'], 'height' => spec['height'], 'alt' => job[:alt],
          'type' => type, 'seo' => spec['seo'] || nil }.compact
      end

      # The rendered template, or nil: a template failing (a Liquid error,
      # a missing include...) skips the artwork, with a warning
      def svg(doc, name, spec, template, title, look)
        Templates.render(template, variables(doc, spec, title, look), site: @site)
      rescue StandardError => e
        warn_once([:artwork, name], "artworks.#{name}: #{Look.relative_path(doc)}: #{e.message}: the artwork is skipped")
        nil
      end

      def variables(doc, spec, title, look)
        data = doc.data
        Templates.variables(
          title, spec, look,
          site: site_text, date: data['date'], date_text: Locale.date(data['date'], @settings['date_format'], @language),
          author: author(data['author']), tags: words(data['tags']), categories: words(data['categories']),
          collection: label(doc), description: description(data['description']), page: front_matter(data),
          logo: @logo, image: spec['image_background'] ? background(doc) : nil
        )
      end

      def words(value)
        Array(value).filter_map { |v| plain(v) }
      end

      def description(value)
        text = plain(value)
        return text if text.nil? || text.length <= DESCRIPTION

        cut = text[0, DESCRIPTION]
        cut = cut[0, cut.rindex(' ')] if cut.include?(' ') && text[DESCRIPTION] != ' '
        "#{cut.sub(/[\s[:punct:]]+\z/, '')}…"
      end

      # The page's front matter a template may use: text, numbers, yes/no,
      # dates and lists of text
      def front_matter(data)
        data.each_with_object({}) do |(key, value), result|
          next if !key.is_a?(String) || HIDDEN.include?(key)

          case value
          when String, Numeric, true, false then result[key] = value
          when Time, Date then result[key] = value.respond_to?(:xmlschema) ? value.xmlschema : value.to_s
          when Array then result[key] = value if value.all?(String)
          end
        end
      end

      def title(doc)
        plain(doc.data['title']) || plain(doc.data['slug']) ||
          (doc.respond_to?(:basename_without_ext) ? doc.basename_without_ext : File.basename(doc.name.to_s, '.*'))
      end

      def author(value)
        value = value['name'] if value.is_a?(Hash)
        value = value.map { |v| v.is_a?(Hash) ? v['name'] : v }.compact.join(', ') if value.is_a?(Array)
        plain(value)
      end

      # Text without HTML tags, or nil
      def plain(value)
        return nil if value.nil? || value.is_a?(Hash) || value.is_a?(Array)

        text = value.to_s.gsub(/<[^>]*>/, '').gsub(/\s+/, ' ').strip
        text.empty? ? nil : text
      end

      # A reference to the site's logo (DataUri.embed), or nil with a warning
      def logo
        return if @settings['logo'].nil?

        uri, reason = DataUri.embed(@site, @settings['logo'], max_bytes: LOGO_BYTES)
        Artwork.logger.warn "artwork: logo #{@settings['logo']} #{reason}: it is left out" if reason
        uri
      end

      # A reference to the page's own image: a file of the site only
      def background(doc)
        image = page_image(doc)
        return if image.nil?

        uri, reason = DataUri.embed(@site, image)
        if reason && !(base = @site.baseurl.to_s).empty? && image.start_with?("#{base}/")
          uri, reason = DataUri.embed(@site, image.delete_prefix(base))
        end
        warn_once([:image, image], "artwork: #{Look.relative_path(doc)}: image #{image} #{reason}: not drawn") if reason
        uri
      end

      def warn_fonts_dir
        return if @settings['fonts'].nil? || @fonts.dir

        Artwork.logger.warn "artwork: fonts #{@settings['fonts']} is not a folder of the site: the system's fonts are used"
      end

      # On CI, a title in a script many machines have no fonts for
      def warn_missing_fonts(title, spec)
        return if spec['format'] == 'svg' || @fonts.dir || !ENV['CI'] || !title.match?(Fonts::NEEDS_FONTS)

        warn_once([:fonts], "artwork: titles such as #{title.inspect} need fonts the build machine may lack: set " \
                            '`fonts:` to a folder of font files of the site, or install Noto fonts ' \
                            '(fonts-noto-cjk, fonts-noto-color-emoji)')
      end

      def warn_once(key, message)
        Artwork.logger.warn(message) if Logger.once?([:artwork, *key, @site.object_id, @site.time])
      end
    end
  end
end
