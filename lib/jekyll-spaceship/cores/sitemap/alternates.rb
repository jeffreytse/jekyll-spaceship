# frozen_string_literal: true

module Jekyll::Spaceship
  module Sitemap
    # hreflang alternates: pages and documents that are translations of
    # each other share a `ref:` (or `translation_key:`) and each has its
    # `lang:`. Every listed translation of a group of two languages or more
    # links to all of them, itself included, as search engines expect.
    module Alternates
      KEYS = %w[ref translation_key].freeze

      def self.apply(entries)
        groups = Hash.new { |hash, key| hash[key] = [] }
        entries.each do |entry|
          key, lang = translation(entry.item)
          groups[key] << [lang, entry] if key
        end
        groups.each_value do |members|
          links = members.uniq(&:first)
          next if links.size < 2

          alternates = links.map { |lang, entry| [lang, entry.loc] }
          members.each { |_, entry| entry.alternates = alternates }
        end
        entries
      end

      # [group key, lang], or nil when the item is not a translation
      def self.translation(item)
        return nil unless item.respond_to?(:data)

        data = item.data
        key = KEYS.map { |name| data[name] }.find { |value| value.is_a?(String) || value.is_a?(Numeric) }
        lang = data['lang']
        return nil if key.nil? || !lang.is_a?(String) || lang.strip.empty?

        [key.to_s, lang.strip]
      end

      private_class_method :translation
    end
  end
end
