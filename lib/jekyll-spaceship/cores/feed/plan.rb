# frozen_string_literal: true

module Jekyll::Spaceship
  module Feed
    # A feed to write: its path, title (not escaped), items in their order
    # (all of them: the feed lists `limit`), the page written (Generator)
    # and, for an archive (RFC 5005), its place among the archives of the
    # feed it belongs to (`current`)
    Spec = Struct.new(:path, :title, :items, :limit, :excerpt_only, :paged, :kind, :page, :archive, :archives,
                      :current, keyword_init: true)

    # The feeds of a build, in order: jekyll-feed's (a feed per configured
    # collection and per category of it, a feed per tag), then group feeds
    # and the feeds of `feeds:`. A feed of `feeds:` at the path of one of
    # jekyll-feed's replaces it, e.g. to list more collections in
    # /feed.xml; other feeds at a taken path are warned of and left out.
    class Plan
      def initialize(site, settings, logger)
        @site = site
        @settings = settings
        @logger = logger
        @title = site.config['title']
        @title = site.config['name'] if @title.nil? || @title == false || @title == ''
      end

      def feeds
        @feeds = {}
        compat_feeds
        tag_feeds if @settings.tags && !@site.tags.empty?
        posts = Items.newest_first(Items.of(@site, ['posts']))
        group_feeds(@settings.groups, posts, chronological(posts), @title, @settings) if @settings.groups
        @settings.feeds.each { |custom| custom_feed(custom) }
        @feeds.values
      end

      # Liquid's capitalize, as jekyll-feed titles collections and categories
      def self.capitalize(name)
        name.to_s.capitalize
      end

      private

      def add(spec)
        taken = @feeds[spec.path]
        if taken.nil? || (taken.kind == :compat && spec.kind == :custom)
          @feeds[spec.path] = spec
        elsif taken.kind != :compat || spec.kind != :compat
          @logger.warn "#{Settings::SPACESHIP}: two feeds are written to #{spec.path}; the first is kept"
        end
      end

      def spec(path, title, items, kind, options = @settings)
        Spec.new(path: Generator.path(path), title: title, items: items, limit: options.posts_limit,
                 excerpt_only: options.excerpt_only, paged: options.paged, kind: kind)
      end

      def titled(*parts)
        parts.compact.reduce(@title) { |title, part| "#{title} | #{part}" }
      end

      def compat_feeds
        @settings.collections.each do |name, meta|
          docs = Items.newest_first(Items.of(@site, [name]))
          prefix = name == 'posts' ? '/feed' : "/feed/#{name}"
          collection = name == 'posts' ? nil : Plan.capitalize(name)
          meta['categories'].each do |category|
            items = docs.select { |doc| Array(doc.data['categories']).any? { |c| c.to_s == category } }
            add(spec("#{prefix}/#{category}.xml", titled(collection, Plan.capitalize(category)), items, :compat))
          end
          add(spec(meta['path'] || "#{prefix}.xml", titled(collection), docs, :compat))
        end
      end

      # A feed per tag of letters, digits and _, as jekyll-feed; group feeds
      # (groups: tags) have every tag
      def tag_feeds
        tags = @settings.tags
        # YAML keeps numbers: tags are compared as text
        by_name = @site.tags.each_with_object({}) { |(tag, docs), all| (all[tag.to_s] ||= []).concat(docs) }
        pool = (tags['only'] || by_name.keys) - tags['except']
        skipped = pool.select { |tag| tag.match?(/[^a-zA-Z0-9_]/) }
        unless skipped.empty?
          @logger.info "tags: no feed for #{skipped.map(&:inspect).join(', ')}, as jekyll-feed writes feeds of " \
                       'tags of letters, digits and _ only; `groups: tags` (jekyll-spaceship: feed-processor) ' \
                       'writes one for every tag'
        end
        (pool - skipped).each do |tag|
          items = Items.newest_first(by_name.fetch(tag, []).uniq.select { |doc| Items.listed?(@site, doc) })
          add(spec("#{tags['path']}#{tag}.xml", titled(tag), items, :compat))
        end
      end

      # A feed per group of items, as pagination groups them; groups whose
      # names slug the same get unique slugs, and a warning
      def group_feeds(grouping, items, found_in, title, options)
        warnings = []
        groups = Paginate::Groups.split(items, [grouping.level], found_in: found_in, warnings: warnings)
        warnings.each { |warning| @logger.warn "#{Settings::SPACESHIP}: groups: #{warning}" }
        groups.each do |group|
          path = Paginate::Groups.format(grouping.path, group)
          add(spec(path, title.nil? ? " | #{group.name}" : "#{title} | #{group.name}", group.items, :group, options))
        end
      end

      def custom_feed(custom)
        items = Items.of(@site, custom.collections).select { |doc| custom.where.match?(doc) }
        items = custom.order.sort(items)
        title = custom.title || @title
        feed = Spec.new(path: custom.path, title: title, items: items, limit: custom.limit,
                        excerpt_only: custom.excerpt_only, paged: custom.paged, kind: :custom)
        add(feed)
        group_feeds(custom.groups, items, chronological(items), title, custom_options(custom)) if custom.groups
      end

      Options = Struct.new(:posts_limit, :excerpt_only, :paged)

      def custom_options(custom)
        Options.new(custom.limit, custom.excerpt_only, custom.paged)
      end

      # The collection's order, which names groups (pagination's found_in)
      def chronological(items)
        items.reverse
      end
    end
  end
end
