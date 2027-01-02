# frozen_string_literal: true

module Jekyll::Spaceship
  # Artwork (see cores/artwork.rb): Artwork::Generator renders the pages'
  # artworks while this processor is in the processors list; once the
  # site is written, this processor writes their files. It handles no page.
  class ArtworkProcessor < Processor
    priority :lowest
    register :site, :post_write

    FONT = "Inter, 'Helvetica Neue', Helvetica, Arial, 'PingFang SC', 'Hiragino Sans GB', " \
           "'Noto Sans CJK SC', 'Microsoft YaHei', 'Apple Color Emoji', 'Noto Color Emoji', sans-serif"

    def self.config
      {
        # files: <output_dir>/<artwork>/<digest>.<png or svg>
        'output_dir' => 'assets/artwork',
        # the PNG converter: a command, or a list with {input}, {output},
        # {width} and {height}; nil: the first of resvg, rsvg-convert, magick
        'command' => nil,
        # seconds the converter may take for an image
        'timeout' => 30,
        # the collections whose pages get artworks, unless an artwork says
        'collections' => ['posts'],
        'palette' => { 'background' => '#0f172a', 'foreground' => '#f8fafc', 'accent' => '#38bdf8' },
        'font_family' => FONT,
        'artworks' => {
          'card' => { 'width' => 1200, 'height' => 630, 'format' => 'png', 'seo' => true, 'skip_if_image' => true,
                      'show' => %w[site date] },
          'background' => { 'width' => 1920, 'height' => 1080, 'format' => 'svg' },
          'thumbnail' => { 'width' => 400, 'height' => 400, 'format' => 'svg' }
        }
      }
    end

    FORMATS = %w[png svg].freeze
    SHOW = %w[site date author tags].freeze
    # what an artwork without its own gets
    ARTWORK = { 'template' => nil, 'width' => 1200, 'height' => 630, 'format' => 'svg', 'seo' => false,
                'skip_if_image' => false, 'show' => [], 'collections' => nil, 'wrap' => 24, 'max_lines' => 3 }.freeze

    # Checks the settings once: a bad value is named in a warning and the
    # default used; an artwork that can't be made is dropped
    def self.normalize_config(config)
      defaults = self.config
      check = Check.new(Logger.new(class_name))
      config['output_dir'] = check.value(config, 'output_dir', defaults) { |v| v.is_a?(String) && !v.strip.delete('/').empty? }
      config['output_dir'] = config['output_dir'].strip.gsub(%r{\A/+|/+\z}, '')
      config['command'] = check.value(config, 'command', defaults) do |v|
        v.nil? || (v.is_a?(String) && !v.strip.empty?) || (v.is_a?(Array) && !v.empty? && v.all?(String))
      end
      config['timeout'] = check.value(config, 'timeout', defaults) { |v| v.is_a?(Numeric) && v.positive? }
      config['collections'] = check.list(config, 'collections', defaults)
      config['palette'] = check.value(config, 'palette', defaults) { |v| v.is_a?(Hash) && v.values.all?(String) }
      config['font_family'] = check.value(config, 'font_family', defaults) { |v| v.is_a?(String) }
      artworks = check.value(config, 'artworks', defaults) { |v| v.is_a?(Hash) }
      config['artworks'] = artworks.each_with_object({}) do |(name, spec), result|
        spec = check.artwork(name.to_s, spec, defaults['artworks'][name.to_s])
        result[name.to_s] = spec if spec
      end
      config
    end

    # Warns of bad settings, named as in _config.yml
    class Check
      def initialize(logger)
        @logger = logger
      end

      def warn(key, value, default)
        @logger.warn "artwork: #{key} can't be #{value.inspect}: #{default.inspect} is used"
      end

      def value(config, key, defaults, path = key)
        value = config[key]
        return value if yield(value)

        warn(path, value, defaults[key])
        defaults[key]
      end

      # A list of names; one name is a list of one
      def list(config, key, defaults, path = key)
        value = config[key].is_a?(String) ? [config[key]] : config[key]
        value(config.merge(key => value), key, defaults, path) { |v| v.is_a?(Array) && v.all?(String) }
      end

      # The artwork's settings with defaults, or nil when it is off or
      # can't be made
      def artwork(name, spec, builtin)
        return nil if [false, nil].include?(spec)
        spec = builtin || {} if spec == true
        unless spec.is_a?(Hash)
          @logger.warn "artwork: artworks.#{name} must be a mapping of settings, not #{spec.inspect}: it is ignored"
          return nil
        end
        defaults = ARTWORK.merge(builtin || {})
        if builtin.nil? && !spec['template'].is_a?(String)
          @logger.warn "artwork: artworks.#{name}.template, an SVG file of the site, is needed: the artwork is ignored"
          return nil
        end

        path = "artworks.#{name}"
        spec = defaults.merge(spec)
        %w[width height wrap max_lines].each do |key|
          spec[key] = value(spec, key, defaults, "#{path}.#{key}") { |v| v.is_a?(Integer) && v.positive? }
        end
        spec['format'] = value(spec, 'format', defaults, "#{path}.format") { |v| FORMATS.include?(v) }
        %w[seo skip_if_image].each do |key|
          spec[key] = value(spec, key, defaults, "#{path}.#{key}") { |v| [true, false].include?(v) }
        end
        spec['show'] = value(spec, 'show', defaults, "#{path}.show") { |v| v.is_a?(Array) && (v - SHOW).empty? }
        spec['collections'] = list(spec, 'collections', defaults, "#{path}.collections") if spec['collections']
        spec
      end
    end

    def process?
      @page.is_a?(Jekyll::Site)
    end

    def on_site_post_write(site)
      Artwork.write(site)
    end
  end
end
