# frozen_string_literal: true

module Jekyll::Spaceship
  module Seo
    # Checks the settings once per build (warnings name _config.yml) while
    # `seo-processor` is in the processors list, and says once per build how to
    # switch while jekyll-seo-tag is loaded: its {% seo %} then writes the
    # tags, and SeoProcessor only adds the ones it left out.
    class Generator < Jekyll::Generator
      safe true
      priority :lowest

      def generate(site)
        return if Seo.processor.nil?

        Seo.settings(site)
        return unless Seo.jekyll_seo_tag? && !Seo.stepped_aside

        Seo.stepped_aside = true
        Seo.logger.info 'jekyll-seo-tag is loaded, so its {% seo %} writes the SEO tags and jekyll-spaceship only ' \
                        'adds the ones it leaves out. To switch, remove jekyll-seo-tag from your Gemfile and ' \
                        'from `plugins:` in _config.yml; nothing else changes.'
      end
    end
  end
end
