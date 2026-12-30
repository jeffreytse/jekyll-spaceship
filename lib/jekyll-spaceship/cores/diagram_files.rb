# frozen_string_literal: true

require 'fileutils'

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
  end
end
