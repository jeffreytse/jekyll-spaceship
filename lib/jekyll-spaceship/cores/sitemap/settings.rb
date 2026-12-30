# frozen_string_literal: true

module Jekyll::Spaceship
  module Sitemap
    # The processor config, checked once per build: a bad or unknown value
    # is warned of, naming _config.yml, and the default used.
    class Settings
      SOURCE = '_config.yml (jekyll-spaceship: sitemap-processor)'
      LASTMOD = %w[auto git].freeze
      # a URL ending so is a sitemap to reference in the sitemap index
      SITEMAP = /\.xml(\.gz)?\z/i.freeze

      SPLIT = [nil, false, 'none', 'false'].freeze

      attr_reader :robots, :lastmod, :pages, :sitemaps, :split

      def initialize(config, defaults, logger)
        @logger = logger
        config = config.is_a?(Hash) ? config : {}
        (config.keys - defaults.keys).each { |key| warn "unknown option `#{key}` is ignored" }
        @robots = boolean(config, 'robots')
        @lastmod = lastmod_mode(config['lastmod'])
        @pages, @sitemaps = includes(config['include'])
        @split = split_mode(config['split'])
      end

      private

      def warn(message)
        @logger.warn "#{SOURCE}: #{message}"
      end

      def boolean(config, key)
        value = config[key]
        return value if [true, false].include?(value)

        warn "#{key} must be true or false, not #{value.inspect}; true is used"
        true
      end

      # :auto, :git or false
      def lastmod_mode(value)
        return false if value == false
        return value.to_sym if LASTMOD.include?(value.to_s)

        warn "lastmod must be auto, git or false, not #{value.inspect}; auto is used"
        :auto
      end

      # :sections or false
      def split_mode(value)
        return false if SPLIT.include?(value)
        return :sections if value.to_s == 'sections'

        warn "split must be sections or none, not #{value.inspect}; none is used"
        false
      end

      # [page URLs, sitemap URLs]: absolute URLs, or paths of the site
      def includes(value)
        list = value.nil? ? [] : value
        unless list.is_a?(Array)
          warn "include must be a list of URLs, not #{value.inspect}"
          return [[], []]
        end

        urls = list.select do |url|
          next true if url.is_a?(String) && url.match?(%r{\A(/|https?://)}i)

          warn "include: #{url.inspect} is not an absolute URL or a path starting with /; it is ignored"
          false
        end
        urls.partition { |url| !url.split(/[?#]/).first.match?(SITEMAP) }
      end
    end
  end
end
