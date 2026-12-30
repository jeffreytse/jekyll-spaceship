# frozen_string_literal: true

require 'cgi'

module Jekyll::Spaceship
  module Seo
    # Text of the tags, as jekyll-seo-tag makes it: Markdown rendered, HTML
    # stripped, whitespace normalized; kept as plain text (unescaped) and
    # escaped where it is written (Tags, JsonLd).
    class Text
      include Jekyll::Filters
      include Liquid::StandardFilters

      def initialize(site)
        @context = Liquid::Context.new({}, {}, { site: site })
        @plain = {}
      end

      # Plain text of a front matter or config value, or nil when empty
      def plain(value)
        return nil if value.nil?

        key = value.is_a?(String) ? value : value.to_s
        return @plain[key] if @plain.key?(key)

        text = normalize_whitespace(strip_html(markdownify(key)))
        # every entity, named ones included
        text = Html.fragment(text).text if text.include?('&')
        @plain[key] = text.empty? ? nil : text
      end

      # The first words, as jekyll-seo-tag's `seo_description_max_words`
      def self.words(text, max)
        return text if text.nil?

        result = text.split(/\s+/, max + 1)[0...max].join(' ')
        result.length < text.length ? "#{result}…" : result
      end

      # At most length characters, cut at a word boundary, marked by "…"
      def self.trim(text, length)
        return text if text.nil? || text.length <= length

        cut = text[0, length]
        cut = cut.sub(/\s+\S*\z/, '') if cut.match?(/\s/)
        "#{cut.sub(/[\s,;:.\-–—]+\z/, '')}…"
      end

      # The text of the first paragraph of rendered content, or nil
      def first_paragraph(html)
        return nil unless html.is_a?(String) && html.include?('<p')

        Html.fragment(html).css('p').each do |p|
          text = normalize_whitespace(p.text)
          return text unless text.empty?
        end
        nil
      end

      # The src of the first image of rendered content, or nil
      def self.first_image(html)
        return nil unless html.is_a?(String) && html.include?('<img')

        Html.fragment(html).css('img[src]').reject { |img| img['class'].to_s.split.include?('emoji') }.map { |img| img['src'].strip }.find do |src|
          !src.empty? && !src.start_with?('data:')
        end
      end

      def uri_escape_text(value)
        uri_escape(value)
      end

      def xmlschema(value)
        date_to_xmlschema(value)
      end
    end
  end
end
