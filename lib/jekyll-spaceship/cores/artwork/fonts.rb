# frozen_string_literal: true

require 'digest'
require 'fileutils'
require 'cgi'
require 'tmpdir'

module Jekyll::Spaceship
  module Artwork
    # The site's own fonts (`fonts:`, a folder of the site), given to the
    # converter so images look the same on every machine: resvg loads the
    # folder itself, converters using fontconfig (rsvg-convert, magick)
    # get a config naming it, through FONTCONFIG_FILE for their command
    # only.
    class Fonts
      EXTENSIONS = %w[.ttf .otf .ttc .woff .woff2].freeze
      # fontconfig's own config, included so system fonts stay available
      SYSTEM_CONFIGS = ['/etc/fonts/fonts.conf', '/opt/homebrew/etc/fonts/fonts.conf',
                        '/usr/local/etc/fonts/fonts.conf'].freeze
      # characters that need fonts many build machines lack
      NEEDS_FONTS = /[\p{Han}\p{Hiragana}\p{Katakana}\p{Hangul}\p{Arabic}\p{Hebrew}\p{Thai}\p{Devanagari}]|\p{Extended_Pictographic}/.freeze

      attr_reader :dir

      # dir: the folder, or nil for none
      def initialize(site, setting)
        @dir = setting && DataUri.resolve_dir(site, setting)
      end

      # the largest font file read
      MAX_BYTES = 50 * 1024 * 1024

      # Digests of font files by [path, size, mtime], kept between builds
      # (jekyll serve) so unchanged fonts aren't read again
      def self.digests
        @digests ||= {}
      end

      # The font files of the folder: regular files inside it, no links,
      # up to MAX_BYTES each
      def files
        @files ||= (@dir ? Dir.glob(File.join(@dir, '**', '*')) : []).select { |file| font?(file) }.sort
      end

      # Changes when a font file is added, removed or changed: part of the
      # cache key of converted images
      def digest
        @digest ||= Digest::SHA256.hexdigest(files.map { |f| "#{f.delete_prefix(@dir)}\0#{file_digest(f)}" }.join("\0"))
      end

      # [arguments, env] for the converter `name`
      def options(name, cache_dir)
        return [[], {}] if @dir.nil?
        return [['--use-fonts-dir', @dir], {}] if name == 'resvg'

        [[], { 'FONTCONFIG_FILE' => fontconfig(cache_dir) }]
      end

      # A fontconfig file with the folder and the system's config
      def fontconfig(cache_dir)
        @fontconfig ||= {}
        @fontconfig[cache_dir] ||= write_fontconfig(cache_dir)
      end

      private

      def font?(file)
        EXTENSIONS.include?(File.extname(file).downcase) && File.file?(file) && !File.symlink?(file) &&
          File.size(file) <= self.class::MAX_BYTES && File.realpath(file).start_with?(File.join(@dir, ''))
      rescue SystemCallError
        false
      end

      def file_digest(file)
        stat = File.stat(file)
        Fonts.digests[[file, stat.size, stat.mtime.to_r]] ||= Digest::SHA256.file(file).hexdigest
      end

      # Written in Jekyll's cache directory, else in a new folder of the
      # temporary one; never through a link
      def write_fontconfig(cache_dir)
        base = ENV['FONTCONFIG_FILE'] if ENV['FONTCONFIG_FILE'] && File.file?(ENV['FONTCONFIG_FILE'])
        base ||= SYSTEM_CONFIGS.find { |path| File.file?(path) }
        dir = cache_dir || Fonts.tmpdir
        file = File.join(dir, "fonts-#{digest[0, 16]}.conf")
        include = base ? "  <include ignore_missing=\"yes\">#{CGI.escapeHTML(base)}</include>\n" : ''
        xml = "<?xml version=\"1.0\"?>\n<!DOCTYPE fontconfig SYSTEM \"fonts.dtd\">\n<fontconfig>\n#{include}" \
              "  <dir>#{CGI.escapeHTML(@dir)}</dir>\n</fontconfig>\n"
        return file if File.file?(file) && !File.symlink?(file) && File.read(file) == xml

        FileUtils.mkdir_p(dir)
        temp = "#{file}.#{Process.pid}.#{Thread.current.object_id}"
        flags = File::WRONLY | File::CREAT | File::EXCL
        flags |= File::NOFOLLOW if defined?(File::NOFOLLOW)
        File.open(temp, flags, 0o644) { |io| io.write(xml) }
        # a rename replaces a link, never what it points to
        File.rename(temp, file)
        file
      end

      # A folder of this process in the temporary one
      def self.tmpdir
        @tmpdir ||= Dir.mktmpdir('jekyll-spaceship-fonts').tap do |dir|
          at_exit { FileUtils.rm_rf(dir) }
        end
      end
    end
  end
end
