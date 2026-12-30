# frozen_string_literal: true

module Jekyll::Spaceship
  module Seo
    # Translations of each other (the sitemap's hreflang alternates and
    # the <link rel="alternate" hreflang> of the SEO tags): pages and
    # documents sharing a `ref:` (or `translation_key:`), each with its
    # `lang:`. A group of two languages or more links to all of them, each
    # page itself included, as search engines expect.
    module Translations
      KEYS = %w[ref translation_key].freeze

      # [group key, lang], or nil when the item is not a translation
      def self.of(item)
        return nil unless item.respond_to?(:data)

        data = item.data
        key = KEYS.map { |name| data[name] }.find { |value| value.is_a?(String) || value.is_a?(Numeric) }
        lang = data['lang']
        return nil if key.nil? || !lang.is_a?(String) || lang.strip.empty?

        [key.to_s, lang.strip]
      end

      # Groups members ([item, value] pairs) by translation: { member =>
      # [[lang, value], ...] } for the members of groups of two languages
      # or more; the first member of a language stands for it
      def self.group(members)
        groups = Hash.new { |hash, key| hash[key] = [] }
        members.each do |item, value|
          key, lang = of(item)
          groups[key] << [lang, value, item] if key
        end
        result = {}.compare_by_identity
        groups.each_value do |list|
          links = list.uniq(&:first)
          next if links.size < 2

          alternates = links.map { |lang, value, _| [lang, value] }
          list.each { |_, _, item| result[item] = alternates }
        end
        result
      end

      # { page URL => [[lang, page URL], ...] } of the pages and documents
      # of a site Jekyll writes, worked out once per build
      def self.index(site)
        build = Seo.build(site)
        build.translations ||= begin
          items = site.pages + site.collections.values.select(&:write?).flat_map(&:docs).select(&:write?)
          members = items.select { |item| KEYS.any? { |key| item.data[key] } }.map { |item| [item, item.url] }
          group(members).each_with_object({}) { |(item, links), index| index[item.url] = links }
        end
      end
    end
  end
end
