# frozen_string_literal: true

module Jekyll::Spaceship
  module Paginate
    # Themes written for jekyll-paginate read `site.paginate` (is the site
    # paginated?) and `site.paginate_path` (to link to page n). While a
    # page paginated with `paginate:` front matter renders, they say what
    # jekyll-paginate would: `site.paginate` is the page size unless
    # `_config.yml` sets it to a number (as a map, it holds the defaults of
    # `paginate:` and isn't what themes expect), and `site.paginate_path` is the pattern of
    # the page's later pages (without the baseurl). The site config is
    # put back once the page is rendered.
    module Themes
      KEYS = %w[paginate paginate_path].freeze

      def self.enter(page)
        pager = page.respond_to?(:pager) ? page.pager : nil
        return unless pager.is_a?(Paginator) && pager.links.respond_to?(:pattern)

        restore(page.site)
        config = page.site.config
        @site = page.site
        @saved = KEYS.to_h { |key| [key, [config.key?(key), config[key]]] }
        config['paginate'] = pager['per_page'] unless config['paginate'].is_a?(Integer)
        config['paginate_path'] = pager.links.pattern
      end

      def self.leave(page)
        restore(page.site)
      end

      # Also before a build, in case a render failed (jekyll serve)
      def self.restore(site)
        return if @saved.nil? || !@site.equal?(site)

        config = site.config
        @saved.each { |key, (present, value)| present ? config[key] = value : config.delete(key) }
        @saved = @site = nil
      end
    end

    Jekyll::Hooks.register(:pages, :pre_render) { |page, _payload| Themes.enter(page) }
    Jekyll::Hooks.register(:pages, :post_render) { |page| Themes.leave(page) }
  end
end
