# frozen_string_literal: true

module Jekyll::Spaceship
  module Paginate
    # Search-friendly metadata of the later pages of `paginate:` pages
    # (page 2 on), so they don't repeat page 1's:
    #
    # - a page with a description gets `description:` (Settings) on its
    #   later pages, ":description (page :num of :max)" by default, or
    #   none with `description: false`; a page without one gets none;
    # - a `canonical_url` copied from page 1 is left out, so SEO plugins
    #   (jekyll-seo-tag) give each page its own URL as its canonical.
    #
    # Pages of jekyll-paginate's and jekyll-paginate-v2's config are left as
    # those plugins make them. The tags in <head> are PaginateProcessor's
    # (`seo: { head:, rel_links: }`).
    module Seo
      PLACEHOLDER = /:(description|title|num|max)\b/.freeze

      # pages: the pages made by Engine; defaults: the site defaults of
      # `paginate:`
      def self.apply(pages, defaults)
        patterns = {}
        pages.each do |page|
          info = page.data['pagination']
          next unless info.is_a?(Hash) && info['mode'] == Engine::MODE && info['page'].to_i > 1

          source = page.respond_to?(:source_page) ? page.source_page : page
          page.data.delete('canonical_url') if page.data['canonical_url'] == source.data['canonical_url']
          pattern = patterns.fetch(source) { patterns[source] = Settings.new(page.data['paginate'], defaults).description }
          # As in the title: on stable pages, the number in the URL
          describe(page, pattern, info.fetch('number', info['page']), info.fetch('max', info['total_pages']))
        end
      end

      def self.describe(page, pattern, num, total)
        description = page.data['description']
        return unless pattern.is_a?(String) && description.is_a?(String) && !description.strip.empty?

        values = { 'description' => description, 'title' => page.data['title'], 'num' => num, 'max' => total }
        page.data['description'] = pattern.gsub(PLACEHOLDER) { values[Regexp.last_match(1)].to_s }
      end

      private_class_method :describe
    end
  end
end
