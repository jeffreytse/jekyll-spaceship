# frozen_string_literal: true

module Jekyll::Spaceship
  module Feed
    # The documents a feed may list, by Jekyll's publish rules: those
    # Jekyll writes (not future-dated, unpublished, or of a collection
    # without output, unless Jekyll publishes them), no drafts unless
    # Jekyll shows them (as jekyll-feed), and none with `feed: false`.
    module Items
      def self.of(site, names)
        names.flat_map { |name| site.collections[name]&.docs || [] }.select { |doc| listed?(site, doc) }
      end

      def self.listed?(site, doc)
        data = doc.data
        data['feed'] != false && doc.write? && (site.show_drafts || data['draft'] != true)
      end

      # By date, the newest first, as jekyll-feed sorts them (the later of
      # equal dates in the collection first)
      def self.newest_first(items)
        items.each_with_index.sort_by { |doc, index| [doc.date, index] }.reverse!.map!(&:first)
      end
    end
  end
end
