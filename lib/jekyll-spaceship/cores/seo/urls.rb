# frozen_string_literal: true

module Jekyll::Spaceship
  module Seo
    # The one canonical URL rule of the site, shared by the SEO tags, the
    # sitemap and pagination:
    #
    # - absolute URLs as Jekyll's absolute_url gives them (site url,
    #   baseurl, escaping), without a double slash when `url` ends in /;
    #   root-relative without a `url`;
    # - a page's path without its trailing index.html, and with
    #   `canonical: { drop_html: true }` (seo-processor) without .html.
    class Urls
      include Jekyll::Filters::URLFilters

      INDEX = %r{/index\.html\z}.freeze
      HTML = /\.html\z/.freeze

      # The rule of a site's build: .html dropped only while seo-processor
      # is in the processors list and asks to
      def self.for(site)
        new(site, drop_html: Seo.processor ? Seo.settings(site).drop_html : false)
      end

      def initialize(site, drop_html: false)
        @site = site
        @context = Liquid::Context.new({}, {}, { site: site })
        @drop_html = drop_html
        @absolute = {}
        url = site.config['url'].to_s.chomp('/')
        @url = url.empty? ? nil : url
      end

      # The absolute URL of a path of the site (an absolute URL is kept)
      def absolute(path)
        return nil if path.nil?

        @absolute[path] ||= begin
          relative = relative_url(path.to_s)
          if @url.nil? || Addressable::URI.parse(relative).absolute?
            relative
          else
            Addressable::URI.parse(@url + relative).normalize.to_s
          end
        end
      end

      # The path a page is known at: without index.html (and .html)
      def page_path(url)
        path = url.to_s.sub(INDEX, '/')
        @drop_html ? path.sub(HTML, '') : path
      end

      # The canonical URL of a page at url
      def canonical(url)
        absolute(page_path(url))
      end

      # Whether the site has a `url`, so URLs are absolute
      def absolute?
        !@url.nil?
      end
    end
  end
end
