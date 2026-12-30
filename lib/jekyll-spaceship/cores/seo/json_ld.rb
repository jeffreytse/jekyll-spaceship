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
          'url' => meta.canonical_url,
          'video' => video(meta)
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
        hash.merge(author_details(meta, author))
      end

      # The schema.org attributes of a Person or Organization the author
      # has besides its name and URL; other keys are left out
      def self.author_details(meta, author)
        details = {
          'affiliation' => affiliation(meta, author['affiliation']),
          'description' => meta.plain(author['description']),
          'email' => text(author['email']),
          'image' => text(author['image']) && meta.absolute_url(author['image'].strip),
          'jobTitle' => meta.plain(author['jobTitle'] || author['job_title']),
          'sameAs' => same_as(author)
        }
        details.compact
      end

      # The author's `links`, else its `social: links:`, as a list
      def self.same_as(author)
        links = author['links']
        links = author['social']['links'] if links.nil? && author['social'].is_a?(Hash)
        links = Array(links).filter_map { |link| text(link) }
        links.empty? ? nil : links
      end

      # An organization: a name, or a map of its name and url
      def self.affiliation(meta, value)
        name, url = value.is_a?(Hash) ? [value['name'], value['url']] : [value, nil]
        name = meta.plain(name)
        return nil unless name

        hash = { '@type' => 'Organization', 'name' => name }
        hash['url'] = text(url) if text(url)
        hash
      end

      # A string's stripped text, or nil
      def self.text(value)
        value.is_a?(String) && !value.strip.empty? ? value.strip : nil
      end

      # The page's video, a VideoObject of the page's title, description,
      # image and date
      def self.video(meta)
        video = meta.video
        return nil unless video

        {
          '@type' => 'VideoObject',
          'contentUrl' => video['url'],
          'description' => meta.description,
          'encodingFormat' => video['type'],
          'height' => video['height'],
          'name' => meta.page_title,
          'thumbnailUrl' => meta.image && meta.image['path'],
          'uploadDate' => meta.date_published,
          'width' => video['width']
        }.compact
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

      private_class_method :author, :author_details, :same_as, :affiliation, :text, :video, :image, :publisher
    end
  end
end
