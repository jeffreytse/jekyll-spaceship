# frozen_string_literal: true

require 'fileutils'

module Jekyll::Spaceship
  # Artwork (README: "Artwork"): images made from templates for the pages
  # of the site, such as a social card, a background and a thumbnail.
  #
  # Generator renders each page's artworks before the site is rendered, so
  # layouts can read `page.artwork`; Templates fills in a Liquid SVG
  # template, Renderer turns it into a PNG when asked to, and the files are
  # written once the site is written (ArtworkProcessor).
  module Artwork
    PROCESSOR = 'Jekyll::Spaceship::ArtworkProcessor'
    BUILTIN = %w[card background thumbnail].freeze
    SVG = 'image/svg+xml'
    PNG = 'image/png'
    JPEG = 'image/jpeg'
    WEBP = 'image/webp'
    # the types of the formats, and the files' extensions
    FORMAT_TYPES = { 'svg' => SVG, 'png' => PNG, 'jpeg' => JPEG, 'webp' => WEBP }.freeze
    EXTENSIONS = { SVG => 'svg', PNG => 'png', JPEG => 'jpg', WEBP => 'webp' }.freeze

    # The artwork-processor in the processors list, or nil
    def self.processor
      Manager.processors.find { |p| p.class.name == PROCESSOR }
    end

    def self.logger
      @logger ||= Logger.new('ArtworkProcessor')
    end

    # The files of the build by path relative to the site destination:
    # SVG text (with references to the files it embeds) or image bytes
    def self.files
      @files ||= {}
    end

    def self.write(site)
      files.each do |path, data|
        dest = File.join(site.dest, path)
        data = DataUri.expand(data) if path.end_with?('.svg')
        next if File.exist?(dest) && File.binread(dest) == data.b

        FileUtils.mkdir_p(File.dirname(dest))
        File.binwrite(dest, data)
      end
    end

    Jekyll::Hooks.register(:site, :after_reset) do
      Artwork.files.clear
      DataUri.embeds.clear
    end
  end
end

require_relative 'artwork/color'
require_relative 'artwork/seed'
require_relative 'artwork/data_uri'
require_relative 'artwork/locale'
require_relative 'artwork/fonts'
require_relative 'artwork/styles'
require_relative 'artwork/look'
require_relative 'artwork/wrap'
require_relative 'artwork/templates'
require_relative 'artwork/renderer'
require_relative 'artwork/generator'
