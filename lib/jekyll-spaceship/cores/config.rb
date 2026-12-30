# frozen_string_literal: true

module Jekyll::Spaceship
  class Config
    CONFIG_NAME = 'jekyll-spaceship'
    DEFAULT_CONFIG = {
      'processors' => [
        'table-processor',
        'mathjax-processor',
        'plantuml-processor',
        'mermaid-processor',
        'polyfill-processor',
        'alert-processor',
        'code-processor',
        'tabs-processor',
        'figure-processor',
        'media-processor',
        'emoji-processor',
        'element-processor',
        'paginate-processor'
      ]
    }

    @@store = {}

    def self.deep_merge(first, second)
      merger = proc do |_, f, s|
        if Hash === f && Hash === s
          f.merge(s, &merger)
        elsif Array === f && Array === s
          s || f
        else
          [:undefined, nil, :nil].include?(s) ? f : s
        end
      end
      first.merge(second.to_h, &merger)
    end

    def self.deep_dig(obj, key)
      if obj.respond_to?(:key?) && obj.key?(key)
        obj[key]
      elsif obj.respond_to?(:each)
        result = nil
        obj.find { |*a| result = self.deep_dig(a.last, key) }
        result
      end
    end

    def self.store(section, default)
      return @@store[section] if default.nil?
      @@store[section] = deep_merge(default, @@store[section])
    end

    # The short names of the processors: "sitemap" for sitemap-processor
    def self.short_names
      @short_names ||= Dir[File.join(__dir__, '../processors/*-processor.rb')]
                       .map { |path| File.basename(path, '-processor.rb') }
    end

    # A processor's settings may sit under its short name (`sitemap:`) or
    # its full name (`sitemap-processor:`); both end up under the full name.
    # Given both, they are merged, the short one winning, with a warning.
    def self.sections(config)
      config = config.dup
      short_names.each do |short|
        next unless config[short].is_a?(Hash)

        full = "#{short}-processor"
        if config[full].is_a?(Hash)
          Logger.warn "both `#{short}` and `#{full}` in _config.yml: merged, `#{short}` wins"
          config[full] = deep_merge(config[full], config[short])
        else
          config[full] = config[short]
        end
        config.delete(short)
      end
      config
    end

    def self.load(config = {})
      config = deep_merge(
        { CONFIG_NAME => DEFAULT_CONFIG },
        sections_of(config)
      )[CONFIG_NAME]
      @@store = config
      self.use_processors(config)
    end

    # The processors to use: `defaults` in the list stands for the default
    # processors, so an opt-in one is added without restating them. Each
    # processor once, however it is named (table, Table, table-processor).
    def self.processors(list)
      list = ['defaults'] if list.nil?
      list = Array(list).flat_map do |name|
        name.to_s == 'defaults' ? DEFAULT_CONFIG['processors'] : [name]
      end
      list.uniq { |name| Register.processor_key(name) }
    end

    # The site config with jekyll-spaceship's sections under full names
    def self.sections_of(config)
      config = config.to_h
      spaceship = config[CONFIG_NAME]
      return config unless spaceship.is_a?(Hash)

      config.merge(CONFIG_NAME => sections(spaceship))
    end

    def self.use_processors(config)
      self.processors(config['processors']).each do |processor|
        next if Register.use(processor)

        Logger.warn "unknown processor `#{processor}` in _config.yml is ignored"
      end
    end

    def self.load_config
      # post load site config for `group :jekyll_plugin`
      Jekyll::Hooks.register :site, :after_init do |site|
        Logger.display_info
        # load config
        self.load(site.config)
        # dispatch site after_init event
        Manager.dispatch(site, :site, :after_init)
      end
    end
  end
end
