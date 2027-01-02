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
      TYPES = { '.png' => PNG, '.jpg' => 'image/jpeg', '.jpeg' => 'image/jpeg', '.webp' => 'image/webp',
                '.gif' => 'image/gif', '.svg' => SVG }.freeze

      def generate(site)
        processor = Artwork.processor
        return if processor.nil?

        @site = site
        @processor = processor
        @settings = processor.config
        @renderer = Renderer.new(@settings, Artwork.logger)
        @templates = templates
        documents.each { |doc| doc.data['artwork'] = artwork(doc) unless doc.data['artwork'] == false }
        @renderer.finish
      end

      private

      # Parsed templates by artwork name; one that can't be read or parsed
      # is left out, with a warning
      def templates
        @settings['artworks'].each_with_object({}) do |(name, spec), result|
          result[name] = Templates.parse(Templates.source(@site, name, spec))
        rescue SystemCallError
          Artwork.logger.warn "artworks.#{name}: no template file #{spec['template']} in the site: the artwork is skipped"
        rescue Liquid::Error => e
          Artwork.logger.warn "artworks.#{name}: template #{spec['template']}: #{e.message}: the artwork is skipped"
        end
      end

      def documents
        names = @templates.keys.flat_map { |name| collections(name) }.uniq
        @site.collections.values_at(*names).compact.flat_map(&:docs)
             .select { |doc| Manager.page_uses?(doc, @processor) }
      end

      def collections(name)
        @settings['artworks'][name]['collections'] || @settings['collections']
      end

      # The page's artworks by name; front matter can leave one out
      # (`card: false`) or give its own file (`card: /img/card.png`)
      def artwork(doc)
        own = doc.data['artwork'].is_a?(Hash) ? doc.data['artwork'] : {}
        title = title(doc)
        @templates.each_with_object({}) do |(name, template), result|
          spec = @settings['artworks'][name]
          next if own[name] == false || !collections(name).include?(doc.collection.label)

          if own[name].is_a?(String)
            result[name] = own_file(own[name], spec, title)
          elsif !(spec['skip_if_image'] && image?(doc))
            entry = render(doc, name, spec, template, title)
            result[name] = entry if entry
          end
        end
      end

      def own_file(url, spec, title)
        type = TYPES[File.extname(url.split(/[?#]/).first.to_s).downcase]
        { 'url' => url, 'type' => type, 'alt' => title, 'seo' => spec['seo'] || nil }.compact
      end

      def image?(doc)
        image = doc.data['image']
        (image.is_a?(Hash) ? image.values.any? : !image.to_s.strip.empty?) || doc.content.to_s.match?(CONTENT_IMAGE)
      end

      def render(doc, name, spec, template, title)
        svg = svg(doc, name, spec, template, title)
        return if svg.nil?

        digest = Digest::SHA256.hexdigest([name, svg, spec['width'], spec['height'], spec['format']].join("\0"))
        data, type = @renderer.image(svg, spec, digest)
        file = "#{Digest::SHA256.hexdigest(data)[0, 16]}.#{type == PNG ? 'png' : 'svg'}"
        path = File.join(@settings['output_dir'], name, file)
        Artwork.files[path] = data
        { 'url' => "/#{path}", 'width' => spec['width'], 'height' => spec['height'], 'alt' => title, 'type' => type,
          'seo' => spec['seo'] || nil }.compact
      end

      # The rendered template, or nil: a template failing (a Liquid error,
      # a missing include...) skips the artwork, with a warning
      def svg(doc, name, spec, template, title)
        Templates.render(template, variables(doc, spec, title), site: @site)
      rescue StandardError => e
        warn_once(name, "artworks.#{name}: #{doc.relative_path}: #{e.message}: the artwork is skipped")
        nil
      end

      def variables(doc, spec, title)
        data = doc.data
        site = { 'title' => plain(@site.config['title'] || @site.config['name']),
                 'description' => plain(@site.config['description']) }
        tags = Array(data['tags']).map { |tag| plain(tag) }
        Templates.variables(title, spec, @settings, site: site, date: data['date'], author: author(data['author']),
                                                    tags: tags)
      end

      def title(doc)
        plain(doc.data['title']) || plain(doc.data['slug']) || doc.basename_without_ext
      end

      def author(value)
        value = value['name'] if value.is_a?(Hash)
        value = value.map { |v| v.is_a?(Hash) ? v['name'] : v }.compact.join(', ') if value.is_a?(Array)
        plain(value)
      end

      # Text without HTML tags, or nil
      def plain(value)
        return nil if value.nil? || value.is_a?(Hash)

        text = value.to_s.gsub(/<[^>]*>/, '').gsub(/\s+/, ' ').strip
        text.empty? ? nil : text
      end

      def warn_once(name, message)
        Artwork.logger.warn(message) if Logger.once?([:artwork, name, @site.object_id, @site.time])
      end
    end
  end
end
