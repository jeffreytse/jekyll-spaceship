# frozen_string_literal: true

module Jekyll::Spaceship
  # The sitemap (README: "Sitemap"): /sitemap.xml and /robots.txt, written
  # as jekyll-sitemap writes them, with Jekyll's publish rules, noindex,
  # redirect and canonical pages left out, extra URLs and sitemaps, git
  # dates, hreflang alternates and a sitemap index for large sites.
  #
  # Generator adds the pages once the other generators have run; once
  # every page is rendered, SitemapProcessor fills them in (Writer), so
  # pages added by later generators and noindex set by layouts count.
  module Sitemap
    PROCESSOR = 'Jekyll::Spaceship::SitemapProcessor'

    # URLs in one sitemap file (sitemaps.org); more make a sitemap index
    LIMIT = 50_000

    class << self
      # changed by specs only
      attr_writer :limit

      def limit
        @limit || LIMIT
      end
    end

    # The sitemap-processor in the processors list, or nil
    def self.processor
      Manager.processors.find { |p| p.class.name == PROCESSOR }
    end

    def self.logger
      @logger ||= Logger.new('SitemapProcessor')
    end
  end
end

require_relative 'sitemap/settings'
require_relative 'sitemap/filters'
require_relative 'sitemap/git'
require_relative 'sitemap/lastmod'
require_relative 'sitemap/entries'
require_relative 'sitemap/alternates'
require_relative 'sitemap/xml'
require_relative 'sitemap/names'
require_relative 'sitemap/sections'
require_relative 'sitemap/writer'
require_relative 'sitemap/generator'
