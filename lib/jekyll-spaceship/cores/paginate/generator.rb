# frozen_string_literal: true

module Jekyll::Spaceship
  module Paginate
    # Paginates the site's pages: a Jekyll generator, so the pages exist
    # before other plugins (sitemap, feed, SEO) and the render.
    #
    # Runs while `paginate-processor` is in the processors list, for pages
    # with `paginate:` front matter or defined in the processor config
    # (ConfigPage, Engine), then for the config of jekyll-paginate and
    # jekyll-paginate-v2, translated onto the same engine (Legacy). A page
    # whose `jekyll-spaceship` front matter turns the processor off is
    # left alone.
    class Generator < Jekyll::Generator
      safe true
      # before the generators of other plugins, which see the pages
      priority :high

      PROCESSOR = 'Jekyll::Spaceship::PaginateProcessor'

      def generate(site)
        processor = Manager.processors.find { |p| p.class.name == PROCESSOR }
        return if processor.nil?

        ignore_paginate_map(site)
        config_pages = ConfigPage.read(site, processor.config['pages'], Logger.new('PaginateProcessor'))
        site.pages.concat(config_pages)
        engine = Engine.new(site, processor).run
        Seo.apply(engine.generated, processor.config['defaults'].is_a?(Hash) ? processor.config['defaults'] : {})
        # its pages keep the page's `pagination:` front matter, which is not theirs to use
        Legacy.new(site, processor, engine).run
        # checked once every generator has added its pages
        Collisions.expect(site, config_pages + engine.generated)
      end

      private

      # `paginate:` in _config.yml is jekyll-paginate's number of posts per
      # page; a map is left out of the site config, so no page (or theme)
      # sees it.
      def ignore_paginate_map(site)
        return unless site.config['paginate'].is_a?(Hash)

        Logger.new('PaginateProcessor').warn(
          'paginate: in _config.yml must be a number (posts per page of jekyll-paginate), so this map is ignored; ' \
          'the defaults of paginate: front matter go under jekyll-spaceship: paginate-processor: defaults:'
        )
        site.config.delete('paginate')
      end
    end

    # Each build starts clean, with or without the processor: what the last
    # one left is taken back, a failed render's site config included
    # (jekyll serve).
    Jekyll::Hooks.register(:site, :after_reset) do |site|
      Paginate.reset_index
      Lists.reset
      Themes.restore(site)
      Collisions.expect(site, [])
      Legacy.reset_warning
    end
  end
end
