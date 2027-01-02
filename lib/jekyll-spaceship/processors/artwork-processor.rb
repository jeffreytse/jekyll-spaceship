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
        # converters run at once; nil: the machine's processor count
        'jobs' => nil,
        # a folder of the site with font files for the converter
        'fonts' => nil,
        # the collections whose pages get artworks, unless an artwork says
        'collections' => ['posts'],
        # the look: a style, the page's colour (seeded, brand or a hex
        # colour), colours and fonts over the style's own
        'style' => 'aurora',
        'color' => 'seeded',
        'palette' => {},
        'font_family' => nil,
        # strftime format of the date; nil: after the site's lang
        'date_format' => nil,
        # an image of the site shown with the site's title
        'logo' => nil,
        # looks of pages matching collections, categories, tags, layouts or path
        'rules' => [],
        'artworks' => {
          'card' => { 'width' => 1200, 'height' => 630, 'format' => 'png', 'seo' => true, 'skip_if_image' => true,
                      'show' => %w[site date], 'max_bytes' => 300_000 },
          'background' => { 'width' => 1920, 'height' => 1080, 'format' => 'svg' },
          'thumbnail' => { 'width' => 400, 'height' => 400, 'format' => 'svg' }
        }
      }
    end

    FORMATS = %w[png jpeg webp svg].freeze
    SHOW = %w[site date author tags].freeze
    # what an artwork without its own gets; wrap nil: from the size
    ARTWORK = { 'template' => nil, 'style' => nil, 'color' => nil, 'palette' => nil, 'font_family' => nil,
                'width' => 1200, 'height' => 630, 'format' => 'svg', 'seo' => false, 'skip_if_image' => false,
                'image_background' => false, 'show' => [], 'collections' => nil, 'wrap' => nil,
                'max_lines' => 3, 'alt' => nil, 'max_bytes' => nil }.freeze
    # names an artwork can't have: they are settings of the page's artwork:
    RESERVED = Artwork::Look::SETTINGS
    RULE_SETTINGS = %w[style color palette font_family].freeze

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
      config['jobs'] = check.value(config, 'jobs', defaults) { |v| v.nil? || (v.is_a?(Integer) && v.positive?) }
      %w[fonts logo date_format].each do |key|
        config[key] = check.value(config, key, defaults) { |v| v.nil? || (v.is_a?(String) && !v.strip.empty?) }
      end
      config['collections'] = check.list(config, 'collections', defaults)
      check.look(config, defaults, '')
      config['style'] ||= defaults['style']
      config['color'] ||= defaults['color']
      config['palette'] ||= {}
      config['rules'] = check.rules(config['rules'])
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
        used = default.nil? ? 'it is ignored' : "#{default.inspect} is used"
        @logger.warn "artwork: #{key} can't be #{value.inspect}: #{used}"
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

      # style, color, palette and font_family of a part of the settings
      # (path: 'artworks.card.', 'rules[0].'...); a bad one is dropped
      def look(config, defaults, path)
        { 'style' => ->(v) { v.is_a?(String) && v.match?(Artwork::Styles::NAME) },
          'color' => ->(v) { Artwork::Look.color?(v) },
          'palette' => ->(v) { v.is_a?(Hash) && v.values.all? { |c| Artwork::Color.hex?(c) } },
          'font_family' => ->(v) { v.is_a?(String) && !v.strip.empty? } }.each do |key, valid|
          next if config[key].nil? || valid.call(config[key])

          warn("#{path}#{key}", config[key], defaults[key])
          config[key] = defaults[key]
        end
        config['palette'] = config['palette'].transform_values { |c| Artwork::Color.normalize(c) } if config['palette']
        config
      end

      def liquid?(value)
        value.is_a?(String) && !value.strip.empty? && Liquid::Template.parse(value, error_mode: :strict) && true
      rescue Liquid::Error
        false
      end

      # The rules that can match: a mapping of match keys and settings
      def rules(rules)
        return [] if rules.nil?
        unless rules.is_a?(Array)
          @logger.warn "artwork: rules must be a list of mappings, not #{rules.inspect}: it is ignored"
          return []
        end

        rules.each_with_index.filter_map { |rule, index| rule(rule, "rules[#{index}]") }
      end

      def rule(rule, path)
        unless rule.is_a?(Hash)
          @logger.warn "artwork: #{path} must be a mapping, not #{rule.inspect}: it is ignored"
          return nil
        end
        rule = rule.dup
        (rule.keys - Artwork::Look::MATCHES - RULE_SETTINGS).each do |key|
          @logger.warn "artwork: #{path}.#{key} is not a setting of a rule: it is ignored"
          rule.delete(key)
        end
        (Artwork::Look::MATCHES - ['path']).each do |key|
          next unless rule.key?(key)

          rule[key] = rule[key].is_a?(String) ? [rule[key]] : rule[key]
          next if rule[key].is_a?(Array) && rule[key].all? { |v| v.is_a?(String) || v.is_a?(Numeric) }

          warn("#{path}.#{key}", rule.delete(key), nil)
        end
        %w[collections categories tags layouts].each { |k| rule[k] = rule[k].map(&:to_s) if rule[k] }
        warn("#{path}.path", rule.delete('path'), nil) if rule.key?('path') && !rule['path'].is_a?(String)
        look(rule, {}, "#{path}.")
        rule.compact
      end

      # The artwork's settings with defaults, or nil when it is off or
      # can't be made
      def artwork(name, spec, builtin)
        return nil if [false, nil].include?(spec)
        if RESERVED.include?(name)
          @logger.warn "artwork: artworks.#{name}: #{name} is a setting of a page's artwork, not a name: it is ignored"
          return nil
        end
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
        %w[width height max_lines].each do |key|
          spec[key] = value(spec, key, defaults, "#{path}.#{key}") { |v| v.is_a?(Integer) && v.positive? }
        end
        %w[wrap max_bytes].each do |key|
          spec[key] = value(spec, key, defaults, "#{path}.#{key}") { |v| v.nil? || (v.is_a?(Integer) && v.positive?) }
        end
        spec['alt'] = value(spec, 'alt', defaults, "#{path}.alt") { |v| v.nil? || liquid?(v) }
        spec['format'] = 'jpeg' if spec['format'] == 'jpg'
        spec['format'] = value(spec, 'format', defaults, "#{path}.format") { |v| FORMATS.include?(v) }
        look(spec, ARTWORK, "#{path}.")
        %w[seo skip_if_image image_background].each do |key|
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
