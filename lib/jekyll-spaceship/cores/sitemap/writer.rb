# frozen_string_literal: true

module Jekyll::Spaceship
  module Sitemap
    # Fills in the pages Generator added, once every page is rendered:
    # sitemap.xml lists Entries; above Sitemap.limit URLs, or with sitemaps
    # in `include:`, it is a sitemap index of sitemap-1.xml, sitemap-2.xml,
    # ... (added to the site's pages here) and the included sitemaps.
    # robots.txt points to sitemap.xml.
    #
    # One pass over the site's items; with `lastmod: git`, two git
    # processes for the whole build.
    module Writer
      def self.finish(site)
        build = Sitemap.builds.delete(site)
        return if build.nil?

        filters = Filters.new(site)
        write_sitemap(site, build, filters) if build.sitemap
        build.robots.output = "Sitemap: #{filters.absolute_url('sitemap.xml')}\n" if build.robots
      end

      def self.write_sitemap(site, build, filters)
        settings = build.settings
        lastmod = Lastmod.new(site, settings.lastmod, Sitemap.logger)
        entries = Alternates.apply(Entries.new(site, settings, filters, lastmod).to_a)
        stylesheet = build.stylesheet ? filters.loc('/sitemap.xsl') : nil
        chunks = entries.each_slice(Sitemap.limit).to_a
        if chunks.size <= 1 && settings.sitemaps.empty?
          build.sitemap.output = Xml.urlset(entries, stylesheet)
          return
        end

        sitemaps = chunks.each_with_index.map do |chunk, index|
          page = Generator.page(site, "sitemap-#{index + 1}.xml")
          page.output = Xml.urlset(chunk, stylesheet)
          site.pages << page
          [filters.loc(page.url), chunk.filter_map(&:lastmod).max_by { |time| Time.iso8601(time) }]
        end
        sitemaps += settings.sitemaps.map { |url| [filters.loc(url), nil] }
        build.sitemap.output = Xml.index(sitemaps, stylesheet)
      end

      private_class_method :write_sitemap
    end
  end
end
