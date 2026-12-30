# frozen_string_literal: true

module Jekyll::Spaceship
  module Feed
    # Adds the feed pages (Plan) while `feed-processor` is in the
    # processors list, as jekyll-feed does, unless the site has its own
    # file at a feed's path (a source file, a page or a static file);
    # Writer fills them in once every page is rendered. With `paged:`, a
    # feed's archives (RFC 5005) are pages too.
    #
    # The lowest priority: after the generators of other plugins. It steps
    # aside while jekyll-feed is loaded, and with jekyll-feed's
    # `disable_in_development: true` in development.
    class Generator < Jekyll::Generator
      safe true
      priority :lowest

      def generate(site)
        processor = Feed.processor
        return if processor.nil? || step_aside?

        settings = Settings.new(site.config['feed'], processor.config, processor.class.config, Feed.logger)
        if settings.disable_in_development && Jekyll.env == 'development'
          Feed.logger.info 'disable_in_development: no feed is written in development'
          return
        end

        taken = (site.pages + site.static_files).to_h { |file| [file.url, true] }
        feeds = Plan.new(site, settings, Feed.logger).feeds.select { |feed| add_page(site, taken, feed) }
        feeds += feeds.flat_map { |feed| archives(site, taken, feed) }
        site.pages.concat(feeds.map(&:page))
        Feed.builds[site] = Build.new(settings, feeds)
      end

      # The path of a feed, from the site root
      def self.path(path)
        path.start_with?('/') ? path : "/#{path}"
      end

      # A page without a source file, written as it is (no layout, no
      # Liquid) and never in the sitemap
      def self.page(site, path)
        page = Jekyll::PageWithoutAFile.new(site, site.source, File.dirname(path), File.basename(path))
        page.content = ''
        page.data['layout'] = nil
        page.data['sitemap'] = false
        page
      end

      private

      # Gives the feed its page, unless its URL is taken: by a file of the
      # site (it keeps it) or by another feed's archive (warned of)
      def add_page(site, taken, feed)
        page = Generator.page(site, feed.path)
        return false if taken[page.url] || File.exist?(site.in_source_dir(feed.path))

        taken[page.url] = feed
        feed.page = page
      end

      # The archives of a paged feed, in date order, the oldest first: full
      # ones only, so an archive never changes once written. An archive
      # whose URL is taken ends the feed's archives.
      def archives(site, taken, feed)
        return [] unless feed.paged

        stem = feed.path.sub(%r{\.[^./]*\z}, '')
        chunks = Items.newest_first(feed.items).reverse.each_slice(feed.paged).select { |c| c.size == feed.paged }
        feed.archives = []
        chunks.each_with_index do |chunk, index|
          archive = Spec.new(path: "#{stem}/archive/#{index + 1}.xml", title: feed.title, items: chunk.reverse,
                             limit: chunk.size, excerpt_only: feed.excerpt_only, paged: false, kind: :archive,
                             archive: index, current: feed)
          unless add_page(site, taken, archive)
            Feed.logger.warn "#{Settings::SPACESHIP}: paged: #{archive.path} is taken, so #{feed.path} has " \
                             "#{index} archive#{index == 1 ? '' : 's'}"
            break
          end
          feed.archives << archive
        end
        feed.archives
      end

      def step_aside?
        return false unless defined?(::JekyllFeed)

        unless Feed.stepped_aside
          Feed.stepped_aside = true
          Feed.logger.info 'jekyll-feed is loaded, so jekyll-spaceship does not write the feeds. To switch, ' \
                           'remove jekyll-feed from your Gemfile and from `plugins:` in _config.yml; ' \
                           'nothing else changes.'
        end
        true
      end
    end

    # What Generator made for a build: the settings and the feeds to fill
    # in, each with its page
    Build = Struct.new(:settings, :feeds)

    class << self
      attr_accessor :stepped_aside

      # site => Build of the build in progress
      def builds
        @builds ||= {}.compare_by_identity
      end
    end

    # Each build starts clean (jekyll serve)
    Jekyll::Hooks.register(:site, :after_reset) do |site|
      Feed.builds.delete(site)
      Feed.stepped_aside = nil
    end
  end
end
