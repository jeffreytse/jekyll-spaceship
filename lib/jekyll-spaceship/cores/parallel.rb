# frozen_string_literal: true

require 'etc'

module Jekyll::Spaceship
  # Opt-in parallel processing (`parallel: true` or a worker count).
  #
  # The html stage of each rendered page is deferred until Jekyll has
  # rendered every page (the :site :post_render hook, before anything is
  # written), then pages are split across forked workers. A worker returns
  # for each page the same entry the page cache keeps (output, processors
  # that handled it, their page state) plus the cache entries processors
  # made (fetched images, rendered diagrams), and the parent restores them
  # as it restores a cached page. Logging of handled pages, excerpts and
  # the cache stay in the parent process.
  #
  # Pages already in the cache are restored without a worker. Without
  # fork (Windows, JRuby) or with few pages left, pages are processed in
  # order in the parent process, as without this option.
  class Parallel
    # fewer pages per worker aren't worth a fork
    MIN_PAGES_PER_WORKER = 8

    @@queue = []
    @@running = false

    # Worker count asked for by the configuration, 0 when off or
    # unavailable.
    def self.workers
      setting = Config.store('parallel', nil)
      return 0 if setting.nil? || setting == false || !self.supported?

      count = setting == true ? Etc.nprocessors : setting.to_i
      count > 1 ? count : 0
    end

    def self.supported?
      Process.respond_to?(:fork) && RUBY_ENGINE == 'ruby' && !Gem.win_platform?
    end

    # Whether the html stage of this page is left for #run.
    def self.defer?(page, container, event)
      return false if @@running || event != :post_render
      return false unless Manager::CACHED_CONTAINERS.include?(container)
      return false unless page.output.is_a?(String)
      return false unless Type.html?(Manager.output_ext(page))

      self.workers > 0
    end

    def self.defer(page, container)
      @@queue << [page, container]
    end

    def self.clear
      @@queue = []
    end

    def self.run
      queue = @@queue
      @@queue = []
      return if queue.empty?

      @@running = true
      pending = queue.reject { |page, _| self.restore_cached(page) }
      count = [self.workers, pending.size / MIN_PAGES_PER_WORKER].min
      if count < 2
        pending.each { |page, container| Manager.dispatch(page, container, :post_render) }
      else
        self.process(pending, count)
      end
    ensure
      @@running = false
    end

    def self.restore_cached(page)
      return false unless Cache.enabled?

      entry = Cache.fetch(self.cache_key(page)) { nil }
      return false if entry.nil?

      self.finish(page, entry)
      true
    end

    def self.cache_key(page)
      Cache.page_key(page, :post_render, page.output)
    end

    def self.process(pending, count)
      keys = pending.map { |page, _| self.cache_key(page) } if Cache.enabled?
      known = Cache.keys
      workers = self.split(pending.each_with_index.to_a, count).map do |slice|
        self.spawn(slice, known)
      end
      results = workers.flat_map { |reader, pid| self.collect(reader, pid) }

      results.sort_by(&:first).each do |index, entry, made|
        made.each { |key, value| Cache.fetch(key) { value } }
        page = pending[index].first
        Cache.fetch(keys[index]) { entry } if keys
        self.finish(page, entry)
      end
    end

    # The block's results for the items, in their order, computed by up to
    # `jobs` threads at once: for work waiting on other programs (image
    # converters), which threads run side by side. An error of the block
    # is raised once every thread is done.
    def self.map(items, jobs)
      jobs = [jobs.to_i, items.size].min
      return items.map { |item| yield(item) } if jobs < 2

      queue = Queue.new
      items.each_with_index { |item, index| queue << [item, index] }
      queue.close
      results = Array.new(items.size)
      errors = []
      Array.new(jobs) do
        Thread.new do
          while (item, index = queue.pop)
            begin
              results[index] = yield(item)
            rescue StandardError => e
              errors << e
            end
          end
        end
      end.each(&:join)
      raise errors.first unless errors.empty?

      results
    end

    # Split pages into `count` slices of about the same size, largest first.
    def self.split(items, count)
      slices = Array.new(count) { [] }
      sizes = Array.new(count, 0)
      items.sort_by { |(page, _), _| -page.output.bytesize }.each do |item|
        smallest = sizes.index(sizes.min)
        slices[smallest] << item
        sizes[smallest] += item.first.first.output.bytesize
      end
      slices.reject(&:empty?)
    end

    def self.spawn(slice, known)
      reader, writer = IO.pipe
      pid = Process.fork do
        reader.close
        writer.binmode
        begin
          writer.write(Marshal.dump([:ok, self.work(slice, known)]))
        rescue Exception => e # rubocop:disable Lint/RescueException
          writer.write(Marshal.dump([:error, e.class.name, e.message, e.backtrace]))
        ensure
          writer.close
          # exit! skips at_exit handlers of the parent process (e.g.
          # coverage), and flushing buffered output too
          $stdout.flush
          $stderr.flush
          exit!(0)
        end
      end
      writer.close
      [reader, pid]
    end

    # In a worker: process each page, and return its cache entry with the
    # cache entries processors made for it.
    def self.work(slice, known)
      slice.map do |(page, container), index|
        before = Cache.keys
        Manager.run_processors(page, container, :post_render)
        made = (Cache.keys - before - known).map { |key| [key, Cache.fetch(key) { nil }] }
        [index, Manager.cache_entry(page, :output), made]
      end
    end

    def self.collect(reader, pid)
      reader.binmode
      data = reader.read
      reader.close
      _, status = Process.wait2(pid)
      raise ProcessorError, "parallel worker #{pid} exited with #{status}" if data.empty?

      result = Marshal.load(data) # rubocop:disable Security/MarshalLoad
      return result[1] if result.first == :ok

      _, name, message, backtrace = result
      raise ProcessorError, message, backtrace if name == ProcessorError.name

      raise ProcessorError, "parallel worker failed: #{name}: #{message}", backtrace
    end

    # Bring the page and the processors to the state processing it would
    # leave them in.
    def self.finish(page, entry)
      Manager.restore_entry(page, :output, entry)
      Manager.after_processors(page)
    ensure
      Manager.release_page_state(page)
    end
  end

  Jekyll::Hooks.register(:site, :post_render, priority: :high) { Parallel.run }
  Jekyll::Hooks.register(:site, :after_reset) { Parallel.clear }
end
