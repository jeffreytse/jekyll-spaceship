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

      def files
        @files ||= @dir ? Dir.glob(File.join(@dir, '**', '*')).select { |f| EXTENSIONS.include?(File.extname(f).downcase) }.sort : []
      end

      # Changes when a font file is added, removed or changed: part of the
      # cache key of converted images
      def digest
        @digest ||= Digest::SHA256.hexdigest(files.map { |f| "#{f.delete_prefix(@dir)}\0#{Digest::SHA256.file(f).hexdigest}" }.join("\0"))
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

      def write_fontconfig(cache_dir)
        base = ENV['FONTCONFIG_FILE'] if ENV['FONTCONFIG_FILE'] && File.file?(ENV['FONTCONFIG_FILE'])
        base ||= SYSTEM_CONFIGS.find { |path| File.file?(path) }
        dir = cache_dir || Dir.tmpdir
        file = File.join(dir, "fonts-#{digest[0, 16]}.conf")
        include = base ? "  <include ignore_missing=\"yes\">#{CGI.escapeHTML(base)}</include>\n" : ''
        xml = "<?xml version=\"1.0\"?>\n<!DOCTYPE fontconfig SYSTEM \"fonts.dtd\">\n<fontconfig>\n#{include}" \
              "  <dir>#{CGI.escapeHTML(@dir)}</dir>\n</fontconfig>\n"
        unless File.file?(file) && File.read(file) == xml
          FileUtils.mkdir_p(dir)
          File.write(file, xml)
        end
        file
      end
    end
  end
end
