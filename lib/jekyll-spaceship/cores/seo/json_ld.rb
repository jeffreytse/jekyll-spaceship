# frozen_string_literal: true

require 'json'

module Jekyll::Spaceship
  module Seo
    # The JSON-LD of a page (schema.org), with jekyll-seo-tag's keys,
    # sorted, without empty ones. Its text is plain text, not HTML, and an
    # image with more than a URL is an ImageObject.
    module JsonLd
      # Characters that could end the <script> or start a comment in it,
      # and line ends invalid in JavaScript: as \u escapes, valid JSON
      ESCAPES = { '<' => '\u003c', '>' => '\u003e', '&' => '\u0026', "\u2028" => '\u2028',
                  "\u2029" => '\u2029' }.freeze
      ESCAPED = Regexp.union(ESCAPES.keys).freeze

      def self.of(meta)
        data = {
          '@context' => 'https://schema.org',
          '@type' => meta.type,
          'author' => author(meta),
          'dateModified' => meta.date_modified,
          'datePublished' => meta.date_published,
          'description' => meta.description,
          'headline' => meta.page_title,
          'image' => image(meta),
          'mainEntityOfPage' => meta.main_entity? ? { '@type' => 'WebPage', '@id' => meta.canonical_url } : nil,
          'name' => meta.name,
          'publisher' => publisher(meta),
          'sameAs' => meta.links,
          'url' => meta.canonical_url
        }
        data.sort.to_h.compact
      end

      # JSON for a <script>: < > & and line separators escaped
      def self.script(data)
        JSON.generate(data).gsub(ESCAPED, ESCAPES)
      end

      def self.author(meta)
        author = meta.author
        return nil unless author['name']

        type = author['type']
        return nil if type && !Meta::AUTHOR_TYPES.include?(type)

        hash = { '@type' => type || 'Person', 'name' => author['name'] }
        hash['url'] = author['url'] if author['url']
        hash
      end

      def self.image(meta)
        image = meta.image
        return nil unless image
        return image['path'] if image.size == 1

        hash = image.reject { |key, _| key == 'path' }
        hash['url'] = image['path']
        hash['@type'] = 'ImageObject'
        hash
      end

      # The site publishes: its social name or title, else the author
      def self.publisher(meta)
        return nil unless meta.logo

        output = { '@type' => 'Organization', 'logo' => { '@type' => 'ImageObject', 'url' => meta.logo } }
        name = meta.publisher_name
        output['name'] = name if name
        output
      end

      private_class_method :author, :image, :publisher
    end
  end
end
