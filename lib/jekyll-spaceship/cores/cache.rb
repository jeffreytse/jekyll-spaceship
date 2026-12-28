# frozen_string_literal: true

module Jekyll::Spaceship
  # Caches results of slow work, such as fetching rendered diagrams, between
  # builds. Uses Jekyll's disk cache (Jekyll 4+), so `jekyll clean`,
  # `--disable-disk-cache` and safe mode apply, and the cache is cleared when
  # the site config changes. Without it (Jekyll 3, or before a site sets the
  # cache directory) values are cached in memory for the current process.
  #
  # Disable with `jekyll-spaceship: { cache: false }` in _config.yml.
  class Cache
    NAME = 'Jekyll::Spaceship'

    @@memory = {}

    def self.fetch(key)
      return yield unless enabled?

      store = backend
      return store[key] if store.key?(key)

      value = yield
      store[key] = value unless value.nil?
      value
    end

    def self.clear
      @@memory.clear
      jekyll_cache&.clear
    end

    def self.enabled?
      Config.store('cache', nil) != false
    end

    def self.backend
      jekyll_cache || @@memory
    end

    def self.jekyll_cache
      return unless defined?(Jekyll::Cache) && Jekyll::Cache.cache_dir

      Jekyll::Cache.new(NAME)
    end

    private_class_method :backend, :jekyll_cache
  end
end
