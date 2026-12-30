# frozen_string_literal: true

module Jekyll::Spaceship
  module Paginate
    # Search-friendly metadata of the pages made for `paginate:` pages
    # (every page but the declaring page itself), so they don't repeat its:
    #
    # - the first page of a group gets `group_description:` (Settings),
    #   ":name - :description" by default, and later pages get
    #   `description:`, ":description (page :num of :max)" by default; on
    #   the later pages of a group, :description is the group's first
    #   page's, so they differ from group to group; with `false` they keep
    #   the description they build on (`group_description: false`: the
    #   declaring page's, for every group); a page without a description
    #   gets none;
    # - a `canonical_url` copied from the declaring page is left out, so
    #   {% seo %} (seo-processor's or jekyll-seo-tag's) gives each page its
    #   own URL as its canonical.
    #
    # Pages of jekyll-paginate's and jekyll-paginate-v2's config are left as
    # those plugins make them. The tags in <head> are PaginateProcessor's
    # (`seo: { head:, rel_links: }`), filled with the shared SEO helpers
    # (Spaceship::Seo::Head, Spaceship::Seo::Urls), or seo-processor's.
    module Seo
      PLACEHOLDER = /:(description|title|num|max)\b/.freeze
      GROUP_PLACEHOLDER = /:(description|title|group\d*|name\d*)\b/.freeze

      # pages: the pages made by Engine; defaults: the site defaults of
      # `paginate:`
      def self.apply(pages, defaults)
        settings = {}
        # the descriptions of the first pages of groups, by URL; Engine
        # adds a group's first page before its later pages
        firsts = {}
        pages.each do |page|
          info = page.data['paginated']
          next unless info.is_a?(Hash) && page.respond_to?(:source_page)

          source = page.source_page
          next if page.equal?(source)

          page.data.delete('canonical_url') if page.data['canonical_url'] == source.data['canonical_url']
          options = settings.fetch(source) { settings[source] = Settings.new(page.data['paginate'], defaults) }
          group = page.pager.respond_to?(:group) ? page.pager.group : nil
          if info['page'].to_i == 1 && group
            describe(page, options.group_description, GROUP_PLACEHOLDER) do |key|
              Urls.format(":#{key}", nil, group: group)
            end
            firsts[page.url] = page.data['description'] if page.data.key?('description')
          else
            page.data['description'] = firsts[info['source']] if group && firsts.key?(info['source'])
            # As in the title: on stable pages, the number in the URL
            num = info.fetch('number', info['page'])
            total = info.fetch('max', info['total_pages'])
            describe(page, options.description, PLACEHOLDER) { |key| { 'num' => num, 'max' => total }[key] }
          end
        end
      end

      # The description from a pattern: :description and :title are the
      # page's, the other placeholders the block's
      def self.describe(page, pattern, placeholder)
        description = page.data['description']
        return unless pattern.is_a?(String) && description.is_a?(String) && !description.strip.empty?

        values = { 'description' => description, 'title' => page.data['title'] }
        page.data['description'] = pattern.gsub(placeholder) do
          key = Regexp.last_match(1)
          (values.key?(key) ? values[key] : yield(key)).to_s
        end
      end

      private_class_method :describe
    end
  end
end
