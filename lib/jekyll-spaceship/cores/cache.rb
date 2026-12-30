# frozen_string_literal: true

require 'digest'
require 'fileutils'

module Jekyll::Spaceship
  # Caches results of slow work between builds: processed pages, and
  # diagrams fetched in pre-fetch mode.
  #
  # Entries live in memory. On Jekyll 4 they are also kept in one pack file
  # in Jekyll's cache directory (`.jekyll-cache`), read once when the cache
  # is first used and written once at the end of a build, only if something
  # changed. One file instead of one per entry keeps disk IO low, and
  # `jekyll clean`, `--disable-disk-cache` and safe mode still apply.
  # Without Jekyll's cache directory (Jekyll 3) the cache lasts for the
  # current process, e.g. while `jekyll serve` runs.
  #
  # Disable with `jekyll-spaceship: { cache: false }` in _config.yml.
  class Cache
    PACK_FILE = File.join('Jekyll--Spaceship', 'pack.marshal')
    PAGE_PREFIX = 'page:'

    @@memory = {}      # key => value
    @@used = {}        # keys read or written during the current build
    @@dirty = false    # memory differs from the pack file
    @@pack = nil       # pack file the memory was loaded from
    @@fingerprint = nil # [site, digest] of the site being built

    # Key for a processed page: its input text, which stage and file types
    # it is, and everything else its result depends on (see fingerprint).
    def self.page_key(page, event, input)
      parts = [
        fingerprint(page.site), event,
        Manager.ext(page), Manager.output_ext(page), input
      ]
      # the processors the page's front matter chose
      setting = Manager.page_setting(page)
      parts << setting.inspect unless setting.nil?
      # files besides the page a processor's result depends on, e.g. the
      # images whose sizes it reads
      Manager.processors.each do |processor|
        next unless processor.respond_to?(:cache_dependency)

        dependency = processor.cache_dependency(page, event)
        parts << dependency unless dependency.nil?
      end
      "#{PAGE_PREFIX}#{Digest::SHA256.hexdigest(parts.join("\0"))}"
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

    # Every file of the plugin: its code, and the scripts and other files
    # it puts in pages (paginate/more.js)
    def self.plugin_digest
      @@plugin_digest ||= begin
        lib = File.expand_path('..', __dir__)
        files = Dir[File.join(lib, '**', '*')].select { |f| File.file?(f) }.sort
        Digest::SHA256.hexdigest(files.map { |f| "#{f.delete_prefix(lib)}\0#{File.binread(f)}" }.join("\0"))
      end
    end

    def self.gem_versions
      Gem.loaded_specs.map { |name, spec| "#{name}-#{spec.version}" }.sort.join(',')
    end

    def self.fetch(key)
      return yield unless enabled?

      load_pack
      if @@memory.key?(key)
        @@used[key] = true
        return @@memory[key]
      end

      value = yield
      unless value.nil?
        @@memory[key] = value
        @@used[key] = true
        @@dirty = true
      end
      value
    end

    # Keys of the entries held, e.g. to find the ones made since.
    def self.keys
      return [] unless enabled?

      load_pack
      @@memory.keys
    end

    def self.clear
      path = pack_path
      File.delete(path) if path && File.exist?(path)
      reset_memory
    end

    def self.enabled?
      Config.store('cache', nil) != false
    end

    # Called when a build starts.
    def self.start_build
      @@used = {}
    end

    # Called when a build has written the site: drop page results no page
    # used (a full build renders every page; incremental builds skip some,
    # so they keep everything), then write the pack file if it changed.
    # Fetched diagrams are kept: pages served from the cache don't fetch
    # them, but they are needed again once such a page is edited.
    def self.flush(site)
      path = pack_path
      return if path.nil? || !enabled?

      unless site.config['incremental']
        unused = @@memory.keys.select do |key|
          key.start_with?(PAGE_PREFIX) && !@@used.key?(key)
        end
        unused.each { |key| @@memory.delete(key) }
        @@dirty ||= !unused.empty?
      end
      # Jekyll deletes its cache directory when the site config changes
      return unless @@dirty || !File.exist?(path)

      write_pack(path)
      @@dirty = false
    rescue StandardError => e
      Logger.new('Cache').warn "cache not saved: #{e.message}"
    end

    def self.pack_path
      return unless defined?(Jekyll::Cache)
      return unless Jekyll::Cache.cache_dir && Jekyll::Cache.disk_cache_enabled

      File.join(Jekyll::Cache.cache_dir, PACK_FILE)
    end

    # Load the pack file of the current cache directory once. Switching to
    # another directory (another site) starts from that site's pack.
    def self.load_pack
      path = pack_path
      return if path.nil? || path == @@pack

      @@pack = path
      @@memory = read_pack(path)
      @@used = {}
      @@dirty = false
    end

    def self.read_pack(path)
      return {} unless File.file?(path)

      data = Marshal.load(File.binread(path)) # rubocop:disable Security/MarshalLoad
      data.is_a?(Hash) ? data : {}
    rescue StandardError
      {} # unreadable or from an incompatible version: start over
    end

    # Write to a temporary file first so a crash never leaves half a pack.
    def self.write_pack(path)
      FileUtils.mkdir_p(File.dirname(path))
      tmp = "#{path}.#{Process.pid}.tmp"
      File.binwrite(tmp, Marshal.dump(@@memory))
      File.rename(tmp, path)
    end

    def self.reset_memory
      @@memory = {}
      @@used = {}
      @@dirty = false
      @@pack = nil
    end

    private_class_method :plugin_digest, :gem_versions, :canonical,
                         :pack_path, :load_pack, :read_pack, :write_pack,
                         :reset_memory
  end

  Jekyll::Hooks.register(:site, :after_reset) { Cache.start_build }
  Jekyll::Hooks.register(:site, :post_write) { |site| Cache.flush(site) }
end
