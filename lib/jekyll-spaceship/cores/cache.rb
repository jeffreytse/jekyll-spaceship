# frozen_string_literal: true

require 'digest'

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
    @@fingerprint = nil # [site, digest] of the site being built

    # Key for a processed page: its input text, which stage and file types
    # it is, and everything else its result depends on (see fingerprint).
    def self.page_key(page, event, input)
      parts = [
        fingerprint(page.site), event,
        Manager.ext(page), Manager.output_ext(page), input
      ]
      "page:#{Digest::SHA256.hexdigest(parts.join("\0"))}"
    end

    # Like a compiler cache: results are only reused with the same site
    # config, plugin code and gem versions (Kramdown, Nokogiri, gemoji...).
    def self.fingerprint(site)
      return @@fingerprint.last if @@fingerprint && @@fingerprint.first.equal?(site)

      digest = Digest::SHA256.hexdigest(
        [VERSION, plugin_digest, gem_versions, canonical(site.config).inspect].join("\0")
      )
      @@fingerprint = [site, digest]
      digest
    end

    # Jekyll reorders config keys while building, so compare configs with
    # their hash keys sorted.
    def self.canonical(value)
      case value
      when Hash
        value.map { |k, v| [k.to_s, canonical(v)] }.sort_by(&:first)
      when Array
        value.map { |v| canonical(v) }
      else
        value
      end
    end

    def self.plugin_digest
      @@plugin_digest ||= begin
        lib = File.expand_path('..', __dir__)
        files = Dir[File.join(lib, '**', '*.rb')].sort
        Digest::SHA256.hexdigest(files.map { |f| File.read(f) }.join("\0"))
      end
    end

    def self.gem_versions
      Gem.loaded_specs.map { |name, spec| "#{name}-#{spec.version}" }.sort.join(',')
    end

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

    private_class_method :backend, :jekyll_cache, :plugin_digest, :gem_versions,
                         :canonical
  end
end
