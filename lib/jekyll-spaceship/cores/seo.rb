# frozen_string_literal: true

module Jekyll::Spaceship
  # SEO (README: "SEO"): the tags jekyll-seo-tag writes, from the same
  # config and front matter, through the same {% seo %} tag, so a site
  # switches by removing the gem. Besides: tags filled into any page's
  # <head> where they are missing (themes without {% seo %}), description
  # and image fallbacks, JSON-LD types that fit the page, hreflang links
  # and one canonical URL rule shared with the sitemap and pagination.
  #
  # Meta works out the values of a page, Tags the elements; Tag renders
  # them for {% seo %} and Head fills them into the <head> of a rendered
  # page (SeoProcessor).
  module Seo
    PROCESSOR = 'Jekyll::Spaceship::SeoProcessor'

    # The seo-processor in the processors list, or nil
    def self.processor
      Manager.processors.find { |p| p.class.name == PROCESSOR }
    end

    def self.logger
      @logger ||= Logger.new('SeoProcessor')
    end

    # Whether jekyll-seo-tag is loaded: its {% seo %} is the one Liquid
    # uses, whichever plugin was loaded first
    def self.jekyll_seo_tag?
      return false unless defined?(::Jekyll::SeoTag)

      tag = Liquid::Template.tags['seo']
      !(tag.is_a?(Class) && tag <= Tag)
    end

    # What a build worked out once: the settings (checked, warned of once)
    # and the translations of the site
    Build = Struct.new(:settings, :translations, :shared, :elements, :items, :left_out, :warned)

    # What every page's Meta shares in a build
    Shared = Struct.new(:settings, :text, :urls)

    class << self
      attr_accessor :stepped_aside

      # site => Build of the build in progress
      def builds
        @builds ||= {}.compare_by_identity
      end

      def build(site)
        builds[site] ||= Build.new
      end

      def shared(site)
        build(site).shared ||= Shared.new(settings(site), Text.new(site), Urls.for(site))
      end

      # The SEO elements (Tags) of the page at url, worked out once per
      # build. The block gives the page's Liquid object and its paginator's
      # (or nil). item: the page or document, else found by its URL, for
      # its rendered content (the Liquid object of a page has its source);
      # tagline: false leaves the tagline out of the title.
      def elements(site, url, item: nil, tagline: true)
        cache = (build(site).elements ||= {})
        cache[[url, tagline]] ||= begin
          page, paginator = yield
          shared = self.shared(site)
          shared = Shared.new(shared.settings.without_tagline, shared.text, shared.urls) unless tagline
          item ||= item_at(site, url)
          Tags.of(Meta.new(site, page, paginator, shared, content: item&.content))
        end
      end

      # Warns of a message once per build
      def warn_once(site, message)
        warned = (build(site).warned ||= {})
        return if warned[message]

        warned[message] = true
        logger.warn message
      end

      # { page URL => keys (Head.keys) its {% seo %} options left out }
      def left_out(site)
        build(site).left_out ||= {}
      end

      # The page or document of the site at url, or nil
      def item_at(site, url)
        items = build(site).items ||= (site.pages + site.documents).each_with_object({}) do |item, index|
          index[item.url] ||= item
        end
        items[url]
      end

      def settings(site)
        build(site).settings ||= begin
          processor = Seo.processor
          Settings.new(processor&.config, SeoProcessor.config, Seo.logger)
        end
      end
    end

    # Each build starts clean (jekyll serve), and a written site's state
    # is let go
    Jekyll::Hooks.register(:site, :after_reset) do |site|
      Seo.builds.delete(site)
      Seo.stepped_aside = nil
    end
    Jekyll::Hooks.register(:site, :post_write) { |site| Seo.builds.delete(site) }
  end
end

require_relative 'seo/urls'
require_relative 'seo/settings'
require_relative 'seo/translations'
require_relative 'seo/text'
require_relative 'seo/author'
require_relative 'seo/meta'
require_relative 'seo/json_ld'
require_relative 'seo/tags'
require_relative 'seo/head'
require_relative 'seo/tag'
require_relative 'seo/generator'
