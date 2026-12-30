# frozen_string_literal: true

module Jekyll::Spaceship
  module Feed
    # A feed of `feeds:` (jekyll-spaceship: feed-processor), or the options
    # group feeds and archives of other feeds take from it
    Custom = Struct.new(:path, :title, :collections, :where, :order, :limit, :excerpt_only, :groups, :paged,
                        keyword_init: true)

    # `groups:`: one feed per value of a field, at path (:group is the
    # value's slug, :name the value)
    Grouping = Struct.new(:level, :path)

    # The config, checked once per build: jekyll-feed's `feed:` keys, with
    # its defaults, and the processor's own options. A bad or unknown value
    # is warned of, naming _config.yml, and the default used.
    class Settings
      SOURCE = '_config.yml (feed)'
      SPACESHIP = '_config.yml (jekyll-spaceship: feed-processor)'
      # jekyll-feed's keys
      KEYS = %w[path posts_limit excerpt_only collections categories tags disable_in_development icon logo].freeze
      FEED_KEYS = %w[path title collections where sort limit excerpt_only groups paged].freeze
      POSTS_LIMIT = 10
      SORT = '-date'

      attr_reader :path, :posts_limit, :excerpt_only, :collections, :tags, :disable_in_development, :icon, :logo,
                  :safe, :groups, :feeds, :paged

      def initialize(feed, options, defaults, logger)
        @logger = logger
        read_feed(feed.is_a?(Hash) ? feed : {})
        options = options.is_a?(Hash) ? options : {}
        (options.keys - defaults.keys).each { |key| warn(SPACESHIP, "unknown option `#{key}` is ignored") }
        @safe = boolean(SPACESHIP, options, 'safe', true)
        @paged = paged_of(SPACESHIP, 'paged', options['paged'])
        @groups = grouping(SPACESHIP, 'groups', options['groups'], nil)
        @feeds = customs(options['feeds'])
      end

      private

      def warn(source, message)
        @logger.warn "#{source}: #{message}"
      end

      # jekyll-feed's options, as it reads them
      def read_feed(feed)
        (feed.keys - KEYS).each { |key| warn(SOURCE, "unknown option `#{key}` is ignored") }
        @path = text(SOURCE, feed, 'path')
        @posts_limit = count(SOURCE, 'posts_limit', feed['posts_limit'], POSTS_LIMIT)
        @excerpt_only = feed['excerpt_only'] ? true : false
        @disable_in_development = feed['disable_in_development'] ? true : false
        @icon = text(SOURCE, feed, 'icon')
        @logo = text(SOURCE, feed, 'logo')
        @collections = collections_of(feed)
        @tags = tags_of(feed['tags'])
      end

      # { name => { 'path' => path or nil, 'categories' => [...] } }, posts
      # included, its path and categories the top-level ones
      def collections_of(feed)
        value = feed['collections']
        list = case value
               when Array then value.to_h { |name| [name.to_s, {}] }
               when Hash then value.to_h { |name, meta| [name.to_s, meta.is_a?(Hash) ? meta : {}] }
               when nil then {}
               else
                 warn(SOURCE, "collections must be a list or a map of collections, not #{value.inspect}")
                 {}
               end
        posts = list['posts'] ||= {}
        list['posts'] = posts.merge('path' => posts['path'] || @path, 'categories' => posts['categories'] || feed['categories'])
        @path ||= list['posts']['path']
        list.transform_values do |meta|
          { 'path' => meta['path'].is_a?(String) ? meta['path'] : nil, 'categories' => names(meta['categories']) }
        end
      end

      def names(value)
        Array(value).map(&:to_s).uniq
      end

      # nil (no tag feeds), or { only, except, path }
      def tags_of(value)
        return nil unless value

        value = {} unless value.is_a?(Hash)
        { 'only' => value['only'] && names(value['only']), 'except' => names(value['except']),
          'path' => value['path'].is_a?(String) ? value['path'] : '/feed/by_tag/' }
      end

      def text(source, config, key)
        value = config[key]
        return nil if value.nil?
        return value if value.is_a?(String) && !value.strip.empty?

        warn(source, "#{key} must be text, not #{value.inspect}; it is ignored")
        nil
      end

      def boolean(source, config, key, default)
        value = config[key]
        return value if [true, false].include?(value)

        warn(source, "#{key} must be true or false, not #{value.inspect}; #{default} is used")
        default
      end

      def count(source, key, value, default)
        return default if value.nil?
        return value if value.is_a?(Integer) && !value.negative?
        return value.to_i if value.is_a?(String) && value.match?(/\A\d+\z/)

        warn(source, "#{key} must be a number of 0 or more, not #{value.inspect}; #{default} is used")
        default
      end

      # false, or the number of entries in each archive; true: posts_limit
      def paged_of(source, key, value)
        return false if value.nil? || value == false
        return @posts_limit if value == true && @posts_limit.positive?
        return value if value.is_a?(Integer) && value.positive?

        warn(source, "#{key} must be true, false or a number of entries above 0, not #{value.inspect}; false is used")
        false
      end

      # A Grouping, or nil: a field name, or a map with on: (pagination's
      # group options) and path:
      def grouping(source, key, value, base)
        return nil if value.nil? || value == false

        spec = value.is_a?(Hash) ? value.transform_keys { |k| k == true ? 'on' : k.to_s } : value
        path = spec.is_a?(Hash) ? spec.delete('path') : nil
        level = Paginate::Groups::Level.new(spec)
        level.errors.each { |error| warn(source, "#{key}: #{error}") }
        return nil unless level.valid?

        unless path.nil? || (path.is_a?(String) && path.include?(':group'))
          warn(source, "#{key}: path must have :group in it, not #{path.inspect}; the default is used")
          path = nil
        end
        Grouping.new(level, path || default_group_path(base, level))
      end

      def default_group_path(base, level)
        return "#{base.sub(/\.[^.\/]*\z/, '')}/:group.xml" if base

        "/feed/#{Jekyll::Utils.slugify(level.field)}/:group.xml"
      end

      def customs(value)
        return [] if value.nil?
        unless value.is_a?(Array)
          warn(SPACESHIP, "feeds must be a list of feeds, not #{value.inspect}")
          return []
        end

        value.each_with_index.filter_map { |spec, index| custom(spec, "feeds[#{index}]") }
      end

      def custom(spec, name)
        unless spec.is_a?(Hash) && spec['path'].is_a?(String) && !spec['path'].strip.empty?
          warn(SPACESHIP, "#{name} needs a path, e.g. { path: /feed/all.xml }; it is ignored")
          return nil
        end
        (spec.keys - FEED_KEYS).each { |key| warn(SPACESHIP, "#{name}: unknown option `#{key}` is ignored") }
        where = Paginate::Where.new(spec['where'])
        order = Paginate::Order.new(spec.key?('sort') ? spec['sort'] : SORT)
        (where.errors + order.errors).each { |error| warn(SPACESHIP, "#{name}: #{error}") }
        path = Generator.path(spec['path'])
        Custom.new(
          path: path, title: text(SPACESHIP, spec, 'title'), collections: names(spec['collections'] || 'posts'),
          where: where, order: order, limit: count(SPACESHIP, "#{name}: limit", spec['limit'], @posts_limit),
          excerpt_only: spec.key?('excerpt_only') ? boolean(SPACESHIP, spec, 'excerpt_only', @excerpt_only) : @excerpt_only,
          groups: grouping(SPACESHIP, "#{name}: groups", spec['groups'], path),
          paged: spec.key?('paged') ? paged_of(SPACESHIP, "#{name}: paged", spec['paged']) : @paged
        )
      end
    end
  end
end
