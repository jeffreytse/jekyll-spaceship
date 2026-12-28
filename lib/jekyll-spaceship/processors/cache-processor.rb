# frozen_string_literal: true

module Jekyll::Spaceship
  class CacheProcessor < Processor
    priority :highest

    def process?
      true
    end

    def on_site_after_init(site)
      @cache_dir = File.join(
        site.source,
        '.jekyll-spaceship'
      )
    end

    def on_handle_markdown(content)
      content
    end

    def on_handle_html(content)
      content
    end

    def next?
      true
    end
  end
end
