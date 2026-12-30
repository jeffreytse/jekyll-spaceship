# frozen_string_literal: true

module Jekyll::Spaceship
  module Sitemap
    # The file names of the sitemaps a sitemap index points to. A file of
    # the site (a page or a static file) is never overwritten: a numbered
    # name it has is skipped for the next free one, with a warning.
    class Names
      # taken: the URLs of the site's own pages and static files
      def initialize(taken, logger)
        @taken = taken
        @logger = logger
        @claimed = {}
      end

      # count free names: base-1.xml, base-2.xml, ...
      def numbered(base, count)
        names = []
        number = 0
        while names.size < count
          number += 1
          name = "#{base}-#{number}.xml"
          next if claimed?(name)

          if site?(name)
            @logger.warn "the site has its own /#{name}, which is kept; the next free name is used"
            next
          end
          names << claim(name)
        end
        names
      end

      # whether the site has its own file at name
      def site?(name)
        @taken.key?("/#{name}")
      end

      # whether another sitemap of this build is written to name
      def claimed?(name)
        @claimed.key?(name)
      end

      def claim(name)
        @claimed[name] = true
        name
      end
    end
  end
end
