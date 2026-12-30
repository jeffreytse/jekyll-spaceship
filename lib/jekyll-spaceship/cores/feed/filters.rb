# frozen_string_literal: true

module Jekyll::Spaceship
  module Feed
    # Jekyll's own Liquid filters, as jekyll-feed's template used them, so
    # titles, URLs and dates come out the same: smartify, strip_html,
    # normalize_whitespace, xml_escape, absolute_url and date_to_xmlschema
    # (the site's time zone).
    class Filters
      include Liquid::StandardFilters
      include Jekyll::Filters

      # what smartify can change: quotes, dashes, ellipses, << >>, entities
      # and escapes; a title without any comes out as it is
      TYPOGRAPHY = /['"`\-.<>&\\]/.freeze

      def initialize(site)
        @site = site
        @context = Liquid::Context.new({}, {}, { site: site })
      end

      # smartify runs Kramdown, about a millisecond a title: only titles it
      # can change go through it, once, and the result is cached
      def smart(value)
        text = value.to_s
        return text unless text.match?(TYPOGRAPHY)

        key = "#{Cache::PAGE_PREFIX}feed-title:#{Digest::SHA256.hexdigest("#{Cache.fingerprint(@site)}\0#{text}")}"
        Cache.fetch(key) { smartify(text) }
      end

      # A path of the site or an absolute URL ("://"), absolute, escaped
      def url(value)
        value = value.to_s
        xml_escape(value.include?('://') ? value : absolute_url(value))
      end

      def xmlschema(input)
        date_to_xmlschema(input)
      end

      # A title as jekyll-feed writes it: smart quotes, no markup, escaped
      def title(value)
        xml_escape(normalize_whitespace(strip_html(smart(value))))
      end
    end
  end
end
