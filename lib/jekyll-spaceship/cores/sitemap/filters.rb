# frozen_string_literal: true

module Jekyll::Spaceship
  module Sitemap
    # Jekyll's own Liquid filters, as jekyll-sitemap's template used them,
    # so URLs and dates come out the same: xml_escape and date_to_xmlschema
    # (the site's time zone). URLs follow the site's canonical rule
    # (Seo::Urls): absolute_url's, without a double slash.
    class Filters
      include Jekyll::Filters

      def initialize(site)
        @context = Liquid::Context.new({}, {}, { site: site })
        @urls = Seo::Urls.for(site)
      end

      # The escaped absolute URL of a path of the site, as <loc>
      def loc(path)
        xml_escape(@urls.absolute(path))
      end

      # The path a page or file at url is listed at (Seo::Urls#page_path)
      def page_path(url)
        @urls.page_path(url)
      end

      def xmlschema(input)
        date_to_xmlschema(input)
      end
    end
  end
end
