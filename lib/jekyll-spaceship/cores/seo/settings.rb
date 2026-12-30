# frozen_string_literal: true

module Jekyll::Spaceship
  module Seo
    # The processor config, checked once per build: a bad or unknown value
    # is warned of, naming _config.yml, and the default used.
    class Settings
      SOURCE = '_config.yml (jekyll-spaceship: seo-processor)'

      attr_reader :inject, :separator, :tagline, :drop_html, :description_fallback, :image_fallback,
                  :description_length, :hreflang

      def initialize(config, defaults, logger)
        @logger = logger
        config = config.is_a?(Hash) ? config : {}
        (config.keys - defaults.keys).each { |key| warn "unknown option `#{key}` is ignored" }
        @inject = boolean(config, 'inject', true)
        @tagline = boolean(config, 'tagline', true)
        @hreflang = boolean(config, 'hreflang', true)
        @separator = separator_of(config['separator'], defaults['separator'])
        canonical = map(config, 'canonical', defaults['canonical'])
        @drop_html = boolean(canonical, 'drop_html', false, 'canonical: ')
        fallbacks = map(config, 'fallbacks', defaults['fallbacks'])
        @description_fallback = boolean(fallbacks, 'description', true, 'fallbacks: ')
        @image_fallback = boolean(fallbacks, 'image', true, 'fallbacks: ')
        @description_length = length_of(config['description_length'], defaults['description_length'])
      end

      # The settings without the tagline in titles
      def without_tagline
        copy = dup
        copy.instance_variable_set(:@tagline, false)
        copy
      end

      private

      def warn(message)
        @logger.warn "#{SOURCE}: #{message}"
      end

      def boolean(config, key, default, prefix = '')
        value = config[key]
        return default if value.nil?
        return value if [true, false].include?(value)

        warn "#{prefix}#{key} must be true or false, not #{value.inspect}; #{default} is used"
        default
      end

      # A map of options; its unknown keys are warned of
      def map(config, key, defaults)
        value = config[key]
        return {} if value.nil?
        unless value.is_a?(Hash)
          warn "#{key} must be a map, e.g. #{defaults.inspect}, not #{value.inspect}; the defaults are used"
          return {}
        end

        (value.keys - defaults.keys).each { |name| warn "#{key}: unknown option `#{name}` is ignored" }
        value
      end

      def separator_of(value, default)
        return default if value.nil?
        return value if value.is_a?(String) && !value.empty?

        warn "separator must be text, not #{value.inspect}; #{default.inspect} is used"
        default
      end

      def length_of(value, default)
        return default if value.nil?
        return value if value.is_a?(Integer) && value >= 50

        warn "description_length must be a number of characters of 50 or more, not #{value.inspect}; " \
             "#{default} is used"
        default
      end
    end
  end
end
