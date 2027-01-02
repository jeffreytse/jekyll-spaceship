# frozen_string_literal: true

require 'fileutils'
require 'shellwords'
require 'tmpdir'
require 'etc'

module Jekyll::Spaceship
  module Artwork
    # Turns an artwork's SVG into the file to write: SVG as it is, PNG,
    # JPEG or WebP through a local converter, kept in Jekyll's cache
    # directory so an unchanged artwork is never converted again. Without
    # a converter, or when it fails, the artwork is written as SVG.
    class Renderer
      extend LocalDiagram

      # Converters tried in turn, with their arguments; a command given as
      # a list has its own, with the same placeholders
      CONVERTERS = {
        'resvg' => %w[--width {width} --height {height} {input} {output}],
        'rsvg-convert' => %w[--width {width} --height {height} --format png --output {output} {input}],
        'magick' => %w[-background none {input} -resize {width}x{height}! {output}]
      }.freeze

      # The converter's path, found on PATH, or nil
      def self.locate(name)
        return (File.file?(name) && File.executable?(name) ? name : nil) if name.include?('/')

        names = Gem.win_platform? ? [name, "#{name}.exe"] : [name]
        find_command(names)
      end

      # Images of the last build by digest: Jekyll may clear its cache
      # directory between builds of one process (jekyll serve)
      def self.memory
        @memory ||= {}
      end

      def initialize(settings, logger, fonts = nil)
        @settings = settings
        @logger = logger
        @fonts = fonts
        @used = {}
        @lock = Mutex.new
      end

      # Keeps the images of this build in memory for the next
      def finish
        Renderer.memory.replace(@used)
      end

      # [data, type] of each [svg, spec, digest]: SVG text, or the bytes
      # of the image. Images not made before are converted side by side,
      # up to `jobs` at once; one digest is converted once.
      def images(list)
        raster = list.reject { |_, spec, _| spec['format'] == 'svg' }
        unless raster.empty?
          converter
          magick if raster.any? { |_, spec, _| spec['format'] != 'png' }
          # the fonts' config is written once, before the converters run
          @fonts&.options(File.basename(converter.first, '.exe'), cache_dir) if converter
        end
        unique = raster.uniq { |_, _, digest| digest }
        made = Parallel.map(unique, jobs) { |svg, spec, digest| [digest, cached(digest, spec) { convert(svg, spec) }] }.to_h
        list.map do |svg, spec, digest|
          next [svg, SVG] if spec['format'] == 'svg'

          made[digest] || [svg, SVG]
        end
      end

      # What an image of the format depends on besides its SVG: the
      # converter's arguments (not the files'), and for JPEG and WebP
      # whether magick is there to make them
      def signature(format)
        command = converter
        return ['none'] if command.nil?

        parts = [command.join("\0")]
        parts << (magick ? 'magick' : 'no magick') unless format == 'png'
        parts
      end

      # [data, type] of one artwork
      def image(svg, spec, digest)
        images([[svg, spec, digest]]).first
      end

      private

      def jobs
        @settings['jobs'] || Etc.nprocessors
      end

      # [data, type] of the digest made before (this process, or the cache
      # directory), else made by the block and kept; an image of another
      # type than asked for (PNG for JPEG without magick) is not kept
      def cached(digest, spec)
        type = FORMAT_TYPES[spec['format']]
        dir = cache_dir
        file = dir && File.join(dir, "#{digest}.#{EXTENSIONS[type]}")
        found = Renderer.memory[digest]
        found ||= [File.binread(file), type] if file && File.file?(file)
        found ||= yield
        return if found.nil?
        return found unless found[1] == type

        @lock.synchronize { @used[digest] = found }
        keep(file, found[0]) if file && !File.file?(file)
        found
      end

      # Writes an image to the cache directory; failing, warns once and
      # goes on: the image is made again next build
      def keep(file, data)
        FileUtils.mkdir_p(File.dirname(file))
        File.binwrite(file, data)
      rescue SystemCallError, IOError => e
        @lock.synchronize do
          next if @cache_warned

          @cache_warned = true
          @logger.warn "can't keep converted images in #{File.dirname(file)} (#{e.message}): they are converted " \
                       'again next build'
        end
      end

      # Jekyll's cache directory, unless caching is off (Jekyll 3: none)
      def cache_dir
        return unless Cache.enabled? && defined?(Jekyll::Cache) && Jekyll::Cache.respond_to?(:cache_dir)
        return unless Jekyll::Cache.cache_dir && Jekyll::Cache.disk_cache_enabled

        File.join(Jekyll::Cache.cache_dir, 'Jekyll--Spaceship', 'artwork')
      end

      # [data, type] of the SVG converted to the artwork's format, or nil.
      # magick writes JPEG and WebP itself; the others make PNG, which
      # magick then turns into JPEG or WebP, if it is there.
      def convert(svg, spec)
        command = converter
        return if command.nil?

        name = File.basename(command.first, '.exe')
        format = spec['format']
        direct = format == 'png' || name == 'magick'
        Dir.mktmpdir('jekyll-spaceship-artwork') do |dir|
          input = File.join(dir, 'artwork.svg')
          output = File.join(dir, "artwork.#{direct ? EXTENSIONS[FORMAT_TYPES[format]] : 'png'}")
          File.write(input, DataUri.expand(svg))
          values = { '{input}' => input, '{output}' => output,
                     '{width}' => spec['width'].to_s, '{height}' => spec['height'].to_s }
          args = command.map { |arg| arg.gsub(/\{(?:input|output|width|height)\}/, values) }
          font_args, env = @fonts ? @fonts.options(name, cache_dir) : [[], {}]
          next unless run([args.first, *font_args, *args.drop(1)], env, output)

          data = File.binread(output)
          next [data, FORMAT_TYPES[format]] if direct

          reformat(data, output, format, dir) || [data, PNG]
        end
      end

      # The PNG as JPEG or WebP through magick, or nil
      def reformat(_data, png, format, dir)
        return if magick.nil?

        output = File.join(dir, "artwork.#{EXTENSIONS[FORMAT_TYPES[format]]}")
        quality = format == 'jpeg' ? %w[-quality 90] : []
        return unless run([magick, png, *quality, output], {}, output)

        [File.binread(output), FORMAT_TYPES[format]]
      end

      # Whether the command made the output; a failure is warned of
      def run(args, env, output)
        options = { stdin_data: '', timeout: @settings['timeout'] }
        options[:env] = env unless env.empty?
        _, stderr, status = LocalDiagram.capture(*args, **options)
        return true if status.success? && File.file?(output)

        @logger.warn "#{File.basename(args.first)} failed: #{stderr.to_s.strip.lines.first&.strip}"
        false
      rescue LocalDiagram::CommandTimeout => e
        @logger.warn "#{File.basename(args.first)} #{e.message}: stopped it"
        false
      rescue SystemCallError => e
        @logger.warn "#{File.basename(args.first)} failed: #{e.message}"
        false
      end

      # magick's path, for JPEG and WebP from a converter making PNG; nil
      # with a warning, once a build, when it isn't there
      def magick
        return @magick if defined?(@magick)

        command = converter
        @magick = if command && File.basename(command.first, '.exe') == 'magick'
                    command.first
                  else
                    Renderer.locate('magick')
                  end
        if @magick.nil? && command
          @logger.warn 'JPEG and WebP artworks need ImageMagick (magick) to convert the PNG of ' \
                       "#{File.basename(command.first)}: they are written as PNG"
        end
        @magick
      end

      # [path, *arguments] of the converter, found once a build, or nil
      # with a warning
      def converter
        return @converter if defined?(@converter)

        @converter = find_converter
      end

      def find_converter
        candidates = case (setting = @settings['command'])
                     when nil then CONVERTERS.keys.map { |name| [name] }
                     when Array then [setting]
                     else [Shellwords.split(setting.to_s)]
                     end
        candidates.each do |name, *args|
          path = Renderer.locate(name)
          next if path.nil?

          args = CONVERTERS[File.basename(name, '.exe')] if args.empty?
          return [path, *args] if args

          @logger.warn "command: #{name} is not a converter known to its arguments: give `command` as a list, " \
                       'with {input} and {output} where the files go. PNG artworks are written as SVG.'
          return nil
        end
        @logger.warn "no converter found (tried #{candidates.map(&:first).join(', ')}): PNG artworks are written as " \
                     'SVG, which link previews do not show. Install resvg, rsvg-convert or ImageMagick, or set `command`.'
        nil
      end
    end
  end
end
