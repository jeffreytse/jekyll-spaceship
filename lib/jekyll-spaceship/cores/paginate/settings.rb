# frozen_string_literal: true

module Jekyll::Spaceship
  module Paginate
    # The options of a page paginated with the `paginate:` front matter:
    #
    #   paginate: posts                  # a collection name
    #
    #   paginate:
    #     collections: [posts, notes]    # collection names
    #     per_page: [5, 10]              # 5 on page 1, then 10
    #     where: { category: news }      # see Where
    #     sort: [-pinned, -date]         # see Order
    #     permalink: page/:num           # later pages, relative to the page
    #     title: ":title - page :num"    # titles of later pages
    #     description: ":description (page :num of :max)"  # of later pages (Seo)
    #     group_description: ":name - :description"         # of the first pages of groups (Seo)
    #     group: tags                    # a page set per tag (Groups)
    #     overview: true                 # the page lists the groups
    #     index: false                   # only the group pages are written
    #     lists: true                    # items get their place in the list (Lists)
    #     stable: true                   # numbered pages keep their items (Paginate.stable_split)
    #
    # `defaults:` in the processor config (jekyll-spaceship:
    # paginate-processor: defaults:) gives the site defaults, checked once
    # per build with Settings.check. Bad values of the page's own options
    # are named in #errors; bad values use their defaults.
    #
    # A translated jekyll-paginate or jekyll-paginate-v2 config (Legacy)
    # adds a Compat, with what that plugin does differently.
    class Settings
      DEFAULTS = {
        'collections' => 'posts',
        'per_page' => 10,
        'where' => nil,
        'sort' => '-date',
        'permalink' => 'page/:num',
        'title' => ':title - page :num',
        'description' => ':description (page :num of :max)',
        'group_description' => ':name - :description',
        'offset' => 0,
        'limit' => 0,
        'group' => nil,
        'overview' => false,
        'index' => true,
        'lists' => false,
        'stable' => false
      }.freeze

      KEYS = DEFAULTS.keys.freeze

      # Former names, named in the unknown option warning
      RENAMED = { 'items' => 'collections' }.freeze

      attr_reader :errors, :collections, :per_page, :where, :order, :permalink, :title, :description, :group_description, :offset, :limit,
                  :levels, :overview, :index, :lists, :stable, :compat

      # A page's `paginate:` front matter uses the new config: a
      # collection name, a map, or true
      def self.page?(page)
        value = page.data['paginate']
        !value.nil? && value != false
      end

      def self.unknown(config)
        config.keys.map(&:to_s) - KEYS
      end

      # The problems of site defaults (a map of options)
      def self.check(defaults)
        return ["must be a map of options, not #{defaults.inspect}"] unless defaults.is_a?(Hash)

        new(defaults).errors
      end

      # front: the page's `paginate:`; site_defaults: options it doesn't
      # set, whose problems Settings.check names; compat: a Compat
      def initialize(front, site_defaults = {}, compat: nil)
        @errors = []
        @compat = compat
        config = page_config(front)
        @valid = !config.nil?
        @own = config.to_h.keys
        site_defaults = site_defaults.is_a?(Hash) ? site_defaults.transform_keys(&:to_s) : {}
        read(DEFAULTS.merge(site_defaults).merge(config.to_h))
        @order = compat.order if compat
      end

      # The `paginator` fields: :spaceship, or a plugin's (Compat)
      def style
        @compat ? @compat.style : :spaceship
      end

      def valid?
        @valid
      end

      private

      def page_config(front)
        case front
        when true then {}
        when String then { 'collections' => front }
        when Hash
          unknown_options(Settings.unknown(front))
          front.transform_keys(&:to_s)
        else
          @errors << "paginate must be a collection name or a map of options, not #{front.inspect}"
          nil
        end
      end

      def unknown_options(unknown)
        return if unknown.empty?

        hints = unknown.filter_map { |key| "#{RENAMED[key]}: for #{key}:" if RENAMED.key?(key) }
        @errors << "unknown paginate options #{unknown.map { |k| "`#{k}`" }.join(', ')} are ignored" +
                   (hints.empty? ? '' : "; use #{hints.join(', ')}")
      end

      # A problem with an option the page sets (any of keys); those of
      # the site defaults are Settings.check's, named once per build
      def problem(keys, message)
        @errors << message if Array(keys).any? { |key| @own.include?(key) }
      end

      def read(config)
        @collections = collections_of(config['collections'])
        @per_page = per_page_of(config['per_page'])
        @where = Where.new(config['where'])
        @where.errors.each { |error| problem('where', "where: #{error}") }
        @order = Order.new(config['sort'])
        @order.errors.each { |error| problem('sort', error) }
        @permalink = text(config, 'permalink') { |v| v.include?(':num') ? nil : 'must have :num' }
        @title = text(config, 'title') { nil }
        @description = description_of(config, 'description')
        @group_description = description_of(config, 'group_description')
        @offset = count(config, 'offset')
        @limit = count(config, 'limit')
        read_groups(config)
      end

      def read_groups(config)
        specs = config['group']
        specs = [specs] unless specs.nil? || specs.is_a?(Array)
        @levels = Array(specs).map { |spec| Groups::Level.new(spec) }
        @levels.each { |level| level.errors.each { |error| problem('group', "group: #{error}") } }
        @levels = @levels.select(&:valid?)
        @overview = boolean(config, 'overview')
        @index = boolean(config, 'index')
        @lists = lists_of(config['lists'])
        read_stable(config)
      end

      def read_stable(config)
        @stable = config['stable']
        unless [true, false].include?(@stable)
          problem 'stable', "stable must be true or false, not #{@stable.inspect}"
          @stable = false
        end
        return unless (@stable || @levels.any? { |level| level.stable == true }) && @permalink.include?(':max')

        problem %w[stable permalink group],
                'permalink: with stable: true, :max (the number of pages) moves numbered pages as items are added'
      end

      def boolean(config, key)
        value = config[key]
        return value if [true, false].include?(value)

        problem key, "#{key} must be true or false, not #{value.inspect}"
        DEFAULTS[key]
      end

      # false, true (lists named after the page and the groups) or a name
      def lists_of(value)
        return value if [true, false].include?(value)
        return value.strip if value.is_a?(String) && !value.strip.empty?

        problem 'lists', "lists must be true, false or a list name, not #{value.inspect}"
        false
      end

      def collections_of(value)
        names = value.is_a?(String) ? value.split(/[,\s]+/) : value
        if names.is_a?(Array) && !names.empty? && names.all? { |n| n.is_a?(String) }
          names = names.map(&:strip).reject(&:empty?)
          return names unless names.empty?
        end
        problem 'collections', "collections must be a collection name or a list of them, not #{value.inspect}"
        [DEFAULTS['collections']]
      end

      def per_page_of(value)
        sizes = value.is_a?(Array) ? value : [value]
        return sizes if !sizes.empty? && sizes.all? { |n| n.is_a?(Integer) && n.positive? }

        problem 'per_page', "per_page must be a positive number or a list of them, not #{value.inspect}"
        [DEFAULTS['per_page']]
      end

      def text(config, key)
        value = config[key]
        issue = value.is_a?(String) ? yield(value) : 'must be text'
        return value if issue.nil?

        problem key, "#{key} #{issue}, not #{value.inspect}"
        DEFAULTS[key]
      end

      # a pattern, or false for none
      def description_of(config, key)
        value = config[key]
        return value if value.is_a?(String) || value == false

        problem key, "#{key} must be text or false, not #{value.inspect}"
        DEFAULTS[key]
      end

      def count(config, key)
        value = config[key]
        return value if value.is_a?(Integer) && !value.negative?

        problem key, "#{key} must be 0 or more, not #{value.inspect}"
        DEFAULTS[key]
      end
    end
  end
end
