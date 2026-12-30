# frozen_string_literal: true

module Jekyll::Spaceship
  module Sitemap
    # Fills in the pages Generator added, once every page is rendered:
    # sitemap.xml lists Entries; above Sitemap.limit URLs, or with sitemaps
    # in `include:`, it is a sitemap index of sitemap-1.xml, sitemap-2.xml,
    # ... (added to the site's pages here) and the included sitemaps. With
    # `split: sections`, it is a sitemap index of one sitemap per section
    # (Sections) and the included sitemaps. A file of the site at one of
    # those paths is kept (Names). robots.txt points to sitemap.xml.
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
        names = Names.new(taken(site, build), Sitemap.logger)
        files = settings.split ? Sections.new(entries, names, Sitemap.logger).files : numbered(entries, names, settings)
        if files.nil? || (files.empty? && settings.sitemaps.empty?)
          build.sitemap.output = Xml.urlset(entries, stylesheet)
          return
        end

        sitemaps = files.map do |name, chunk|
          page = Generator.page(site, name)
          page.output = Xml.urlset(chunk, stylesheet)
          site.pages << page
          [filters.loc(page.url), chunk.filter_map(&:lastmod).max_by { |time| Time.iso8601(time) }]
        end
        sitemaps += settings.sitemaps.map { |url| [filters.loc(url), nil] }
        build.sitemap.output = Xml.index(sitemaps, stylesheet)
      end

      # [[file name, entries]] of sitemap-1.xml, ...; nil for one sitemap
      def self.numbered(entries, names, settings)
        chunks = entries.each_slice(Sitemap.limit).to_a
        return nil if chunks.size <= 1 && settings.sitemaps.empty?

        names.numbered('sitemap', chunks.size).zip(chunks)
      end

      # The URLs of the site's own pages and static files
      def self.taken(site, build)
        own = [build.sitemap, build.robots]
        (site.pages + site.static_files).each_with_object({}) do |file, taken|
          taken[file.url] = true unless own.any? { |page| page.equal?(file) }
        end
      end

      private_class_method :write_sitemap, :numbered, :taken
    end
  end
end
