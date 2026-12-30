# frozen_string_literal: true

module Jekyll::Spaceship
  # The sitemap (see cores/sitemap.rb): Sitemap::Generator adds
  # /sitemap.xml and /robots.txt while this processor is in the processors
  # list; once the site is rendered, this processor writes them
  # (Sitemap::Writer). It handles no page.
  class SitemapProcessor < Processor
    priority :lowest
    register :site, :post_render

    def self.config
      {
        # write /robots.txt (with a Sitemap: line), unless the site has one
        'robots' => true,
        # auto, git (last commit of the source file) or false
        'lastmod' => 'auto',
        # more URLs to list: absolute, or paths of the site; sitemaps
        # (.xml, .xml.gz) are referenced from a sitemap index
        'include' => [],
        # none, or sections: a sitemap index of one sitemap per section
        # (posts, pages and each other collection)
        'split' => 'none'
      }
    end

    def process?
      @page.is_a?(Jekyll::Site)
    end

    def on_site_post_render(site)
      Sitemap::Writer.finish(site)
    end
  end
end
