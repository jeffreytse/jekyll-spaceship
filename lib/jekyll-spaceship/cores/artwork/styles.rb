# frozen_string_literal: true

require 'yaml'

module Jekyll::Spaceship
  module Artwork
    # Styles: a folder of templates (card, background, thumbnail) with a
    # style.yml of defaults (palette, font_family, surface, title_size,
    # line_height). The built-in ones ship with the gem; a site's own are
    # folders of `_artwork/`, whose missing files are taken from the
    # built-in style of the same name, else from aurora.
    class Styles
      DIR = File.expand_path('../../assets/artwork', __dir__)
      BUILTIN = %w[aurora light minimal bold].freeze
      DEFAULT = 'aurora'
      SITE_DIR = '_artwork'
      NAME = /\A[A-Za-z0-9][\w-]*\z/.freeze
      SURFACES = %w[background color].freeze

      def self.builtin?(name)
        BUILTIN.include?(name)
      end

      # The built-in template of a style, or nil
      def self.builtin_source(style, artwork)
        file = File.join(DIR, style, "#{artwork}.svg.liquid")
        File.file?(file) ? File.read(file, encoding: 'UTF-8') : nil
      end

      def self.builtin_settings(style)
        @builtin_settings ||= {}
        @builtin_settings[style] ||= YAML.safe_load(File.read(File.join(DIR, style, 'style.yml'))).freeze
      end

      def initialize(site, logger)
        @site = site
        @logger = logger
        @settings = {}
      end

      # The style's folder of the site, or nil
      def site_dir(name)
        return unless name.is_a?(String) && name.match?(NAME)

        @site_dirs ||= {}
        return @site_dirs[name] if @site_dirs.key?(name)

        @site_dirs[name] = DataUri.resolve_dir(@site, File.join(SITE_DIR, name))
      end

      def known?(name)
        name.is_a?(String) && name.match?(NAME) && (Styles.builtin?(name) || !site_dir(name).nil?)
      end

      # The template of an artwork in a style: the site's file, else the
      # built-in one of the style, else aurora's; nil when none has one
      def source(style, artwork)
        if (dir = site_dir(style))
          file = File.join(dir, "#{artwork}.svg")
          return File.read(file, encoding: 'UTF-8') if File.file?(file) && inside?(file, dir)
        end
        (Styles.builtin?(style) && Styles.builtin_source(style, artwork)) || Styles.builtin_source(DEFAULT, artwork)
      end

      # The style's defaults: aurora's, the built-in style's, then the
      # site's style.yml
      def settings(style)
        @settings[style] ||= begin
          settings = Styles.builtin_settings(DEFAULT).dup
          settings = merge(settings, Styles.builtin_settings(style)) if style != DEFAULT && Styles.builtin?(style)
          merge(settings, site_settings(style))
        end
      end

      private

      def merge(base, more)
        base.merge(more) { |key, a, b| key == 'palette' ? a.merge(b) : b }
      end

      def inside?(file, dir)
        File.realpath(file).start_with?(File.join(dir, ''))
      rescue SystemCallError
        false
      end

      # The valid settings of the site's style.yml; the others are named
      # in a warning
      def site_settings(style)
        dir = site_dir(style)
        file = dir && File.join(dir, 'style.yml')
        return {} unless file && File.file?(file) && inside?(file, dir)

        data = YAML.safe_load(File.read(file, encoding: 'UTF-8'))
        return warn(style, 'style.yml', data, 'a mapping') || {} unless data.is_a?(Hash)

        data.each_with_object({}) do |(key, value), result|
          if valid?(key, value)
            result[key] = key == 'palette' ? value.transform_values { |v| Color.normalize(v) } : value
          else
            warn(style, key, value, 'it is ignored')
          end
        end
      rescue Psych::Exception => e
        @logger.warn "artwork: #{SITE_DIR}/#{style}/style.yml: #{e.message}: it is ignored"
        {}
      end

      def valid?(key, value)
        case key
        when 'palette' then value.is_a?(Hash) && value.values.all? { |v| Color.hex?(v) }
        when 'font_family' then value.is_a?(String) && !value.strip.empty?
        when 'surface' then SURFACES.include?(value)
        when 'title_size', 'line_height', 'char_width' then value.is_a?(Numeric) && value.positive?
        else false
        end
      end

      def warn(style, key, value, what)
        @logger.warn "artwork: #{SITE_DIR}/#{style}/style.yml: #{key} can't be #{value.inspect}: #{what}"
        nil
      end
    end
  end
end
