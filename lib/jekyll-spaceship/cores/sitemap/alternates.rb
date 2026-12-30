# frozen_string_literal: true

module Jekyll::Spaceship
  module Sitemap
    # hreflang alternates (Seo::Translations): every listed translation of
    # a group of two languages or more links to all of them, itself
    # included, as search engines expect.
    module Alternates
      def self.apply(entries)
        alternates = Seo::Translations.group(entries.filter_map { |entry| [entry.item, entry] if entry.item })
        entries.each do |entry|
          links = entry.item && alternates[entry.item]
          entry.alternates = links.map { |lang, other| [lang, other.loc] } if links
        end
        entries
      end
    end
  end
end
