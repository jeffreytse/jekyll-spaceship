# frozen_string_literal: true

module Jekyll::Spaceship
  module Paginate
    # The options of a page paginated with the `paginate:` front matter:
    #
    #   paginate: posts                  # a collection name
    #
    #   paginate:
    #     items: [posts, notes]          # collections
    #     per_page: [5, 10]              # 5 on page 1, then 10
    #     where: { category: news }      # see Where
    #     sort: [-pinned, -date]         # see Order
    #     permalink: page/:num           # later pages, relative to the page
    #     title: ":title - page :num"    # titles of later pages
    #
    # `paginate:` in _config.yml, as a map, gives the defaults. Bad values
    # are named in #errors and their defaults used.
    class Settings
      DEFAULTS = {
        'items' => 'posts',
        'per_page' => 10,
        'where' => nil,
        'sort' => '-date',
        'permalink' => 'page/:num',
        'title' => ':title - page :num',
        'offset' => 0,
        'limit' => 0
      }.freeze

      KEYS = DEFAULTS.keys.freeze

      attr_reader :errors, :items, :per_page, :where, :order, :permalink, :title, :offset, :limit

      # A page's `paginate:` front matter uses the new config: a
      # collection name, a map, or true
      def self.page?(page)
        value = page.data['paginate']
        !value.nil? && value != false
      end

      # The site defaults: `paginate:` in _config.yml when it is a map (a
      # number is jekyll-paginate's config)
      def self.site(site)
        value = site.config['paginate']
        value.is_a?(Hash) ? value : {}
      end

      def self.unknown(config)
        config.keys.map(&:to_s) - KEYS
      end

      def initialize(front, site_defaults = {})
        @errors = []
        config = page_config(front)
        @valid = !config.nil?
        config = DEFAULTS.merge(site_defaults.to_h).merge(config.to_h)
        read(config)
      end

      def valid?
        @valid
      end

      private

      def page_config(front)
        case front
        when true then {}
        when String then { 'items' => front }
        when Hash
          unknown = Settings.unknown(front)
          @errors << "unknown paginate options #{unknown.map { |k| "`#{k}`" }.join(', ')} are ignored" unless unknown.empty?
          front.transform_keys(&:to_s)
        else
          @errors << "paginate must be a collection name or a map of options, not #{front.inspect}"
          nil
        end
      end

      def read(config)
        @items = items_of(config['items'])
        @per_page = per_page_of(config['per_page'])
        @where = Where.new(config['where'])
        @where.errors.each { |error| @errors << "where: #{error}" }
        @order = Order.new(config['sort'])
        @errors.concat(@order.errors)
        @permalink = text(config, 'permalink') { |v| v.include?(':num') ? nil : 'must have :num' }
        @title = text(config, 'title') { nil }
        @offset = count(config, 'offset')
        @limit = count(config, 'limit')
      end

      def items_of(value)
        names = value.is_a?(String) ? value.split(/[,\s]+/) : value
        if names.is_a?(Array) && !names.empty? && names.all? { |n| n.is_a?(String) }
          names = names.map(&:strip).reject(&:empty?)
          return names unless names.empty?
        end
        @errors << "items must be a collection name or a list of them, not #{value.inspect}"
        [DEFAULTS['items']]
      end

      def per_page_of(value)
        sizes = value.is_a?(Array) ? value : [value]
        return sizes if !sizes.empty? && sizes.all? { |n| n.is_a?(Integer) && n.positive? }

        @errors << "per_page must be a positive number or a list of them, not #{value.inspect}"
        [DEFAULTS['per_page']]
      end

      def text(config, key)
        value = config[key]
        problem = value.is_a?(String) ? yield(value) : 'must be text'
        return value if problem.nil?

        @errors << "#{key} #{problem}, not #{value.inspect}"
        DEFAULTS[key]
      end

      def count(config, key)
        value = config[key]
        return value if value.is_a?(Integer) && !value.negative?

        @errors << "#{key} must be 0 or more, not #{value.inspect}"
        DEFAULTS[key]
      end
    end
  end
end
