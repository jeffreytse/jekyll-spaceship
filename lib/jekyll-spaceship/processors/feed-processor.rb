# frozen_string_literal: true

module Jekyll::Spaceship
  # The feeds (see cores/feed.rb): Feed::Generator adds the feed pages
  # while this processor is in the processors list; once the site is
  # rendered, this processor writes them (Feed::Writer). It handles no
  # page. jekyll-feed's `feed:` config applies; these are its own options.
  class FeedProcessor < Processor
    priority :lowest
    register :site, :post_render

    def self.config
      {
        # entries' content made readable in feed readers: no scripts or
        # styles, absolute URLs, fallbacks of what the processors render
        'safe' => true,
        # a feed per value of a field of the posts: tags, categories, ...
        # or { on: tags, path: /feed/tags/:group.xml, slugify: ..., where: ... }
        'groups' => nil,
        # more feeds: [{ path:, title:, collections:, where:, sort:,
        # limit:, excerpt_only:, groups:, paged: }]
        'feeds' => [],
        # archived feeds (RFC 5005): true or the entries per archive
        'paged' => false
      }
    end

    def process?
      @page.is_a?(Jekyll::Site)
    end

    def on_site_post_render(site)
      Feed::Writer.finish(site)
    end
  end
end
