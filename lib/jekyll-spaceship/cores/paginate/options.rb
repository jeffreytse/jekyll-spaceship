# frozen_string_literal: true

module Jekyll::Spaceship
  module Paginate
    # A paginated page's options: jekyll-paginate-v2's `pagination:` site
    # config gives the defaults, the page's `pagination:` front matter
    # enables pagination and overrides them.
    module Options
      # jekyll-paginate-v2's options and defaults, except `sort_reverse`:
      # newest first unless set (jekyll-paginate-v2 #230).
      DEFAULTS = {
        'enabled' => false,
        'collection' => 'posts',
        'offset' => 0,
        'per_page' => 10,
        'permalink' => '/page:num/',
        'title' => ':title - page :num',
        'page_num' => 1,
        'sort_reverse' => true,
        'sort_field' => 'date',
        'limit' => 0,
        'trail' => { 'before' => 0, 'after' => 0 },
        'indexpage' => nil,
        'extension' => 'html',
        'debug' => false,
        'legacy' => false
      }.freeze

      # read by jekyll-paginate-v2 without a default
      V2_KEYS = (DEFAULTS.keys + %w[category tag locale title_suffix legacy_source]).freeze

      # Spaceship's only addition (see the README): it is about URLs
      ADDITIONS = %w[canonical_urls].freeze

      KNOWN = (V2_KEYS + ADDITIONS).freeze

      # Filters that `paginate:` front matter has (Where), named in the
      # warning about them
      PAGINATE_FILTERS = %w[
        category_any category_none tag_any tag_none locale_any locale_none
        where year date_from date_to
      ].freeze

      def self.site(site)
        config = site.config['pagination']
        config.is_a?(Hash) ? config : {}
      end

      # Whether the site config turns pagination off for every page
      def self.site_disabled?(site)
        config = site.config['pagination']
        config.is_a?(Hash) && config.key?('enabled') && !config['enabled']
      end

      def self.page(page)
        config = page.data['pagination']
        config.is_a?(Hash) ? config : nil
      end

      def self.enabled?(page)
        config = page(page)
        !config.nil? && config['enabled'] ? true : false
      end

      def self.merge(site_config, page_config)
        options = Jekyll::Utils.deep_merge_hashes(DEFAULTS, site_config)
        options = Jekyll::Utils.deep_merge_hashes(options, page_config)
        # deprecated: used only without a title, as jekyll-paginate-v2 does
        suffix = options.delete('title_suffix')
        options['title'] = ":title#{suffix}" if options['title'].nil? && !suffix.nil?
        options
      end

      def self.unknown(config)
        config.keys.map(&:to_s) - KNOWN
      end
    end
  end
end
