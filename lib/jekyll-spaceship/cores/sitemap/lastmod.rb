# frozen_string_literal: true

module Jekyll::Spaceship
  module Sitemap
    # The <lastmod> of an item (`lastmod:` option):
    #
    # - auto: `last_modified_at`, else the item's own date (a post's or
    #   dated document's, or a page's `date:`), else a static file's
    #   modification time, as jekyll-sitemap; none otherwise. An undated
    #   document has none: the date Jekyll 4 gives it is the build time;
    # - git: `last_modified_at`, else the last commit of the item's source
    #   file (Git), else as auto;
    # - false: none.
    class Lastmod
      def initialize(site, mode, logger)
        @site = site
        @mode = mode
        @git = mode == :git ? Git.dates(site.source, logger) : nil
      end

      # A Time, Date or date string, or nil
      def of(item)
        return nil unless @mode

        data = item.respond_to?(:data) ? item.data : {}
        data['last_modified_at'] || git(item) || Lastmod.date(item, @site) || modified_time(item)
      end

      # The date an item declares (nil without one): a post's or dated
      # document's, or a page's front matter `date:`
      def self.date(item, site)
        if item.is_a?(Jekyll::Document)
          date = item.data['date']
          # Document#date sets the build time on an undated document
          date unless date.nil? || date.equal?(site.time)
        elsif item.respond_to?(:data)
          item.data['date']
        end
      end

      private

      def git(item)
        return nil if @git.nil?

        @git[Lastmod.source_path(item)]
      end

      def modified_time(item)
        item.modified_time if item.is_a?(Jekyll::StaticFile)
      end

      # The item's source file, relative to the site source
      def self.source_path(item)
        item.relative_path.to_s.sub(%r{\A/+}, '')
      end
    end
  end
end
