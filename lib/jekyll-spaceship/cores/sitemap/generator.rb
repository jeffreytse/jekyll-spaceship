# frozen_string_literal: true

module Jekyll::Spaceship
  module Sitemap
    # Adds /sitemap.xml and /robots.txt to the site's pages while
    # `sitemap-processor` is in the processors list, unless the site has
    # its own file there (a page or a static file); Writer fills them in
    # once every page is rendered.
    #
    # The lowest priority: after pagination and the generators of other
    # plugins, whose pages are listed. It steps aside while jekyll-sitemap
    # is loaded.
    class Generator < Jekyll::Generator
      safe true
      priority :lowest

      def generate(site)
        processor = Sitemap.processor
        return if processor.nil? || step_aside?

        settings = Settings.new(processor.config, processor.class.config, Sitemap.logger)
        taken = (site.pages + site.static_files).to_h { |file| [file.url, true] }
        sitemap = Generator.page(site, 'sitemap.xml') unless taken['/sitemap.xml']
        robots = Generator.page(site, 'robots.txt') if settings.robots && !taken['/robots.txt']
        files = [sitemap, robots].compact
        site.pages.concat(files)
        Sitemap.builds[site] = Build.new(settings, sitemap, robots, taken.key?('/sitemap.xsl'))
      end

      # A page without a source file, written as it is (no layout, no
      # Liquid) and never listed itself
      def self.page(site, name)
        page = Jekyll::PageWithoutAFile.new(site, site.source, '', name)
        page.content = ''
        page.data['layout'] = nil
        page.data['sitemap'] = false
        page
      end

      private

      def step_aside?
        return false unless defined?(::Jekyll::JekyllSitemap)

        unless Sitemap.stepped_aside
          Sitemap.stepped_aside = true
          Sitemap.logger.info 'jekyll-sitemap is loaded, so jekyll-spaceship does not write the sitemap. To switch, ' \
                              'remove jekyll-sitemap from your Gemfile and from `plugins:` in _config.yml; ' \
                              'nothing else changes.'
        end
        true
      end
    end

    # What Generator made for a build: the settings, the pages to fill in
    # (nil when the site has its own) and whether it has a sitemap.xsl
    Build = Struct.new(:settings, :sitemap, :robots, :stylesheet)

    class << self
      attr_accessor :stepped_aside

      # site => Build of the build in progress
      def builds
        @builds ||= {}.compare_by_identity
      end
    end

    # Each build starts clean (jekyll serve)
    Jekyll::Hooks.register(:site, :after_reset) do |site|
      Sitemap.builds.delete(site)
      Sitemap.stepped_aside = nil
    end
  end
end
