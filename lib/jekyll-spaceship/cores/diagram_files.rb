# frozen_string_literal: true

require 'fileutils'
require 'open3'

module Jekyll::Spaceship
  # SVG files of diagrams rendered at build time ('pre-build' mode), by
  # path relative to the site destination; written once the site is
  # written. Shared by the diagram processors.
  class DiagramFiles
    @@files = {}

    def self.files
      @@files
    end

    def self.write(site)
      @@files.each do |path, svg|
        dest = File.join(site.dest, path)
        next if File.exist?(dest) && File.read(dest) == svg

        FileUtils.mkdir_p(File.dirname(dest))
        File.write(dest, svg)
      end
    end

    Jekyll::Hooks.register(:site, :after_reset) { DiagramFiles.files.clear }
    Jekyll::Hooks.register(:site, :post_write) { |site| DiagramFiles.write(site) }
  end

  # Helpers for processors rendering diagrams with a local command.
  module LocalDiagram
    # Modes rendering diagrams with a local command; failures fall back to
    # 'pre-fetch'
    LOCAL_MODES = ['pre-build', 'pre-build-inline'].freeze
    PRE_FETCH_MODES = (LOCAL_MODES + ['pre-fetch']).freeze

    # Image data for a rendered svg: inline, or a file of the site
    def svg_data(svg, digest, mode)
      return { 'type' => 'image/svg+xml', 'body' => svg } if mode == 'pre-build-inline'

      path = File.join(config['svg_dir'], "#{digest[0, 16]}.svg")
      DiagramFiles.files[path] = svg
      # kept with the page, for a page restored from the cache or a worker
      (page_state['svg_files'] ||= {})[path] = svg
      { 'type' => 'url', 'body' => "#{page.site.baseurl}/#{path}" }
    end

    # A restored page skips the markdown stage: register its svg files again
    def restore_from_cache(page, handled)
      super
      return unless self.config['mode'] == 'pre-build'

      DiagramFiles.files.merge!(page_state['svg_files'] || {})
    end

    # The first executable named `names` in `dirs`, then on PATH
    def find_command(names, dirs = [])
      dirs += ENV.fetch('PATH', '').split(File::PATH_SEPARATOR)
      dirs.product(names).map { |dir, name| File.join(dir, name) }
        .find { |bin| File.file?(bin) && File.executable?(bin) }
    end

    # Raised when a command runs longer than its timeout
    class CommandTimeout < StandardError; end

    # [stdout, stderr, status] of the command, given stdin_data; like
    # Open3.capture3, but a command running longer than timeout seconds is
    # killed, with the processes it started (e.g. a browser), and
    # CommandTimeout raised. env: variables of the command's environment.
    def self.capture(*command, stdin_data:, timeout:, env: nil)
      group = Gem.win_platform? ? { new_pgroup: true } : { pgroup: true }
      command = [env, *command] if env && !env.empty?
      Open3.popen3(*command, **group) do |stdin, stdout, stderr, wait|
        out = Thread.new { stdout.read }
        err = Thread.new { stderr.read }
        input = Thread.new do
          stdin.write(stdin_data)
        rescue IOError, SystemCallError
          nil # the command closed its input
        ensure
          stdin.close unless stdin.closed?
        end
        unless wait.join(timeout)
          kill_group(wait.pid)
          wait.join
          [input, out, err].each { |thread| thread.join(1) || thread.kill }
          raise CommandTimeout, "timed out after #{timeout} seconds"
        end
        input.join
        [out.value, err.value, wait.value]
      end
    end

    def self.kill_group(pid)
      Process.kill(:KILL, Gem.win_platform? ? pid : -pid)
    rescue SystemCallError
      nil # already gone
    end
  end
end
