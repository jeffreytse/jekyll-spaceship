# frozen_string_literal: true

module Jekyll::Spaceship
  module Sitemap
    # One <url> of the sitemap: its escaped loc and lastmod, the item it
    # lists (nil for an `include:` URL) and its hreflang alternates, as
    # [hreflang, escaped href] pairs
    Entry = Struct.new(:loc, :lastmod, :item, :alternates)

    # What the sitemap lists, in jekyll-sitemap's order: the documents of
    # every written collection (by collection name), the HTML pages, then
    # the HTML, XHTML and PDF static files; `include:` URLs last.
    #
    # Left out, as by jekyll-sitemap: `sitemap: false`, collections without
    # output, other pages and static files (feeds, assets, ...), and the
    # 404 page. Left out too:
    #
    # - what Jekyll does not publish: unpublished or future-dated items
    #   (unless `unpublished:` or `future: true`), and documents Jekyll does
    #   not write;
    # - noindex pages: `noindex: true`, `robots:` front matter with
    #   noindex, or a <meta name="robots"> with noindex in the output;
    # - redirects (jekyll-redirect-from's `redirect_to:` and its pages);
    # - pages whose `canonical_url` is another URL.
    class Entries
      EXTENSIONS = %w[.htm .html .xhtml .pdf].freeze
      HTML_EXTENSIONS = %w[.html .xhtml .htm].freeze
      NOT_FOUND = '/404.html'
      NOINDEX = /\bnoindex\b/i.freeze
      META_ROBOTS = /<meta\s[^>]*name\s*=\s*["']?robots\b[^>]*>/i.freeze

      def initialize(site, settings, filters, lastmod)
        @site = site
        @settings = settings
        @filters = filters
        @lastmod = lastmod
      end

      def to_a
        entries = items.filter_map do |item|
          next unless listed?(item)

          loc = @filters.loc(Entries.path(item))
          next if canonical_elsewhere?(item, loc)

          Entry.new(loc, lastmod(item), item, nil)
        end
        entries + @settings.pages.map { |url| Entry.new(@filters.loc(url), nil, nil, nil) }
      end

      # The URL path an item is listed at: a folder for its index.html
      def self.path(item)
        item.url.gsub('/index.html', '/')
      end

      private

      def items
        docs = @site.collections.values.sort_by(&:label).select(&:write?).flat_map(&:docs).select(&:write?)
        pages = @site.pages.select { |page| html_page?(page) && page.url != NOT_FOUND }
        files = @site.static_files.select do |file|
          EXTENSIONS.include?(file.extname) && file.name != '404.html' && (!file.respond_to?(:write?) || file.write?)
        end
        docs + pages + files
      end

      # as Jekyll's site.html_pages
      def html_page?(page)
        HTML_EXTENSIONS.include?(page.output_ext) || page.url.end_with?('/')
      end

      def listed?(item)
        data = item.respond_to?(:data) ? item.data : {}
        data['sitemap'] != false && published?(item, data) && !noindex?(item, data) && !redirect?(data)
      end

      def published?(item, data)
        return false if data['published'] == false && !@site.unpublished
        return true if @site.future

        date = Entries.time(Lastmod.date(item, @site))
        date.nil? || date <= @site.time
      end

      def noindex?(item, data)
        return true if data['noindex'] == true || data['robots'].to_s.match?(NOINDEX)

        output = item.respond_to?(:output) ? item.output : nil
        return false unless output.is_a?(String) && output.include?('noindex')

        output.scan(META_ROBOTS).any? { |tag| tag.match?(/content\s*=\s*["']?[^"'>]*noindex/i) }
      end

      def redirect?(data)
        value = data['redirect_to']
        return true if value.is_a?(String) ? !value.strip.empty? : (value.is_a?(Array) && !value.empty?)

        data['redirect'].is_a?(Hash) && data['redirect']['to']
      end

      def canonical_elsewhere?(item, loc)
        canonical = item.respond_to?(:data) ? item.data['canonical_url'] : nil
        return false unless canonical.is_a?(String) && !canonical.strip.empty?

        @filters.loc(canonical.strip.gsub('/index.html', '/')) != loc
      end

      def lastmod(item)
        value = @lastmod.of(item)
        value.nil? || value.to_s.empty? ? nil : @filters.xmlschema(value)
      end

      # A Time from a front matter date (Time, Date or string), or nil
      def self.time(value)
        case value
        when Time then value
        when Date then value.to_time
        when String then Jekyll::Utils.parse_date(value) rescue nil
        end
      end
    end
  end
end
