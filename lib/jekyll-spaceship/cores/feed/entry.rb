# frozen_string_literal: true

module Jekyll::Spaceship
  module Feed
    # An <entry> of a document, its values escaped, read as jekyll-feed's
    # template reads them: the same id, link, title, dates, author,
    # categories, summary and image. Content is Content's.
    class Entry
      attr_reader :lang, :title, :link, :published, :updated, :id, :author, :categories,
                  :summary, :image

      def initialize(doc, site, filters)
        @doc = doc
        @site = site
        @filters = filters
        data = doc.data
        # {% if post.lang %}: '' is true in Liquid
        @lang = data['lang'].nil? || data['lang'] == false ? nil : filters.xml_escape(data['lang'])
        @title = filters.title(data['title'])
        @url = filters.absolute_url(doc.url)
        @link = filters.xml_escape(@url)
        @published = filters.xmlschema(doc.date)
        @updated = filters.xmlschema(present(data['last_modified_at']) ? data['last_modified_at'] : doc.date)
        @id = filters.xml_escape(filters.absolute_url(doc.id))
        @author = Entry.author(post_author(data), site, filters)
        @categories = categories_of(data).map { |term| filters.xml_escape(term) }
        @summary = summary_of(data)
        @image = image_of(data['image'])
      end

      # The entry's content as HTML (CDATA-safe), or nil without
      # (excerpt_only: the document's own `feed: { excerpt_only: }` wins)
      def content(content, excerpt_only)
        own = @doc.data['feed'].is_a?(Hash) ? @doc.data['feed']['excerpt_only'] : nil
        return nil if [true, false].include?(own) ? own : excerpt_only

        Entry.cdata(content.of(@doc, @url).strip)
      end

      # The time <updated> stands for, to compare entries
      def updated_at
        Time.iso8601(@updated)
      end

      # [name, email, uri] escaped, or nil: a name, or a map of name, email
      # and uri; a name may be a key of site.data.authors. A map without a
      # name gives an empty name (jekyll-feed wrote the map).
      def self.author(value, site, filters)
        return nil unless present(value)

        authors = site.data['authors']
        value = authors[value] || value if authors.is_a?(Hash) && (value.is_a?(String) || value.is_a?(Numeric))
        if value.is_a?(Hash)
          name = value['name']
          name = '' unless present(name) && !name.is_a?(Hash) && !name.is_a?(Array)
          # `| default: nil`: an empty email or uri is none
          [filters.xml_escape(name), *[value['email'], value['uri']].map { |v| present(v) ? filters.xml_escape(v) : nil }]
        else
          [filters.xml_escape(value), nil, nil]
        end
      end

      # Liquid's truth and `default`: not nil, false, '' or []
      def self.present(value)
        !(value.nil? || value == false || (value.respond_to?(:empty?) && value.empty?))
      end

      # CDATA content, its end token escaped
      def self.cdata(text)
        text.gsub(']]>', ']]]]><![CDATA[>')
      end

      private

      def present(value)
        Entry.present(value)
      end

      def post_author(data)
        author = data['author']
        return author if present(author)

        authors = data['authors']
        first = authors.is_a?(Array) ? authors.first : nil
        present(first) ? first : @site.config['author']
      end

      # category, or categories; then tags
      def categories_of(data)
        category = data['category']
        terms = present(category) ? [category] : Array(data['categories'])
        terms + Array(data['tags'])
      end

      # description, or the excerpt, as text
      def summary_of(data)
        value = present(data['description']) ? data['description'] : data['excerpt']
        return nil unless present(value)

        Entry.cdata(@filters.normalize_whitespace(@filters.strip_html(value.to_s)))
      end

      def image_of(value)
        value = value['path'] || value if value.is_a?(Hash)
        present(value) ? @filters.url(value) : nil
      end
    end
  end
end
