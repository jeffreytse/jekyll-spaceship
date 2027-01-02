# frozen_string_literal: true

require 'fileutils'
require 'shellwords'
require 'tmpdir'

module Jekyll::Spaceship
  module Artwork
    # Turns an artwork's SVG into the file to write: SVG as it is, PNG
    # through a local converter, kept in Jekyll's cache directory so an
    # unchanged artwork is never converted again. Without a converter, or
    # when it fails, a PNG artwork is written as SVG.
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

      # PNGs of the last build by digest: Jekyll may clear its cache
      # directory between builds of one process (jekyll serve)
      def self.memory
        @memory ||= {}
      end

      def initialize(settings, logger)
        @settings = settings
        @logger = logger
        @used = {}
      end

      # Keeps the PNGs of this build in memory for the next
      def finish
        Renderer.memory.replace(@used)
      end

      # [data, type] of the artwork: SVG text, or PNG bytes
      def image(svg, spec, digest)
        return [svg, SVG] unless spec['format'] == 'png'

        png = cached(digest) { convert(svg, spec) }
        png ? [png, PNG] : [svg, SVG]
      end

      private

      def cached(digest)
        file = cache_dir && File.join(cache_dir, "#{digest}.png")
        data = Renderer.memory[digest] || (file && File.file?(file) ? File.binread(file) : nil)
        data ||= yield
        return if data.nil?

        @used[digest] = data
        if file && !File.file?(file)
          FileUtils.mkdir_p(File.dirname(file))
          File.binwrite(file, data)
        end
        data
      end

      # Jekyll's cache directory, unless caching is off (Jekyll 3: none)
      def cache_dir
        return unless Cache.enabled? && defined?(Jekyll::Cache) && Jekyll::Cache.respond_to?(:cache_dir)
        return unless Jekyll::Cache.cache_dir && Jekyll::Cache.disk_cache_enabled

        File.join(Jekyll::Cache.cache_dir, 'Jekyll--Spaceship', 'artwork')
      end

      def convert(svg, spec)
        command = converter
        return if command.nil?

        Dir.mktmpdir('jekyll-spaceship-artwork') do |dir|
          input = File.join(dir, 'artwork.svg')
          output = File.join(dir, 'artwork.png')
          File.write(input, svg)
          values = { '{input}' => input, '{output}' => output,
                     '{width}' => spec['width'].to_s, '{height}' => spec['height'].to_s }
          args = command.map { |arg| arg.gsub(/\{(?:input|output|width|height)\}/, values) }
          _, stderr, status = LocalDiagram.capture(*args, stdin_data: '', timeout: @settings['timeout'])
          next File.binread(output) if status.success? && File.file?(output)

          @logger.warn "#{File.basename(command.first)} failed: #{stderr.to_s.strip.lines.first&.strip}"
          nil
        end
      rescue LocalDiagram::CommandTimeout => e
        @logger.warn "#{File.basename(command.first)} #{e.message}: stopped it"
        nil
      rescue SystemCallError => e
        @logger.warn "#{File.basename(command.first)} failed: #{e.message}"
        nil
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
