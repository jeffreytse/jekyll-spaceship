# frozen_string_literal: true

module Jekyll::Spaceship
  module Sitemap
    # Jekyll's own Liquid filters, as jekyll-sitemap's template used them,
    # so URLs and dates come out the same: absolute_url (site url, baseurl,
    # escaping), xml_escape and date_to_xmlschema (the site's time zone).
    class Filters
      include Jekyll::Filters

      def initialize(site)
        @context = Liquid::Context.new({}, {}, { site: site })
      end

      # The escaped absolute URL of a path of the site, as <loc>
      def loc(path)
        xml_escape(absolute_url(path))
      end

      def xmlschema(input)
        date_to_xmlschema(input)
      end
    end
  end
end
