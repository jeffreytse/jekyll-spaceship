# frozen_string_literal: true

module Jekyll::Spaceship
  module Feed
    # {% feed_meta %}: the <link> to the feed for a page's <head>, as
    # jekyll-feed writes it, so themes (minima...) need no change. Nothing
    # without feed-processor in the processors list. Left to jekyll-feed
    # when it is loaded: it registers its own tag.
    #
    # An argument chooses another feed of the site, by its path, as text or
    # a variable: {% feed_meta /feed/tags/ruby.xml %}, {% feed_meta
    # page.feed %}; it is titled as that feed is. jekyll-feed ignores it.
    class MetaTag < Liquid::Tag
      include Jekyll::Filters::URLFilters

      def initialize(tag_name, markup, parse_context)
        super
        @argument = markup.strip
      end

      def render(context)
        return Feed.unused(context.registers[:site]) if Feed.processor.nil?

        # Jekyll's URL filters read the site from it
        @context = context
        site = context.registers[:site]
        config = site.config
        title = config['title'] || config['name']
        build = Feed.builds[site]
        # the posts' feed: `feed: path`, or `feed: collections: posts: path`
        path = build&.settings&.path || config.dig('feed', 'path') || 'feed.xml'
        chosen = chosen(context)
        if chosen
          path = Generator.path(chosen)
          feed = build&.feeds&.find { |spec| spec.path == path }
          title = feed.title if feed
        end
        attributes = { type: 'application/atom+xml', rel: 'alternate', href: absolute_url(path) }
        attributes[:title] = title if title
        "<link #{attributes.map { |k, v| "#{k}=#{v.to_s.encode(xml: :attr)}" }.join(' ')} />"
      end

      private

      def chosen(context)
        return nil if @argument.empty?

        value = @argument.match?(%r{\A[/'"]}) ? @argument.delete("'\"") : context[@argument]
        value.is_a?(String) && !value.strip.empty? ? value.strip : nil
      end
    end

    # jekyll-feed loaded first keeps its tag; loaded after, it replaces this
    # Without feed-processor, {% feed_meta %} writes nothing: said once per
    # build, so a theme's tag doesn't silently lose a site its feed link
    def self.unused(site)
      Logger.new('FeedProcessor').warn(
        '{% feed_meta %} writes nothing: add feed-processor to the processors ' \
        'of jekyll-spaceship in _config.yml, or use jekyll-feed'
      ) if site && Logger.once?([:feed_meta, site.object_id, site.time])
      ''
    end

    Liquid::Template.register_tag('feed_meta', MetaTag) unless defined?(::JekyllFeed)
  end
end
