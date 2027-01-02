# frozen_string_literal: true

require 'base64'
require 'digest'
require 'nokogiri'

module Jekyll::Spaceship
  module Artwork
    # Images of the site embedded in an artwork as data URIs: a file of the
    # site's source only (never a URL, never a path or link out of it, nor
    # one the site excludes), of a known type checked by its content, up to
    # a size.
    #
    # An artwork's SVG holds a reference to the file (embed), which is
    # turned into the data URI only when the SVG is converted or written
    # (expand), so the SVGs of a build don't each hold a copy.
    module DataUri
      MAX_BYTES = 5 * 1024 * 1024
      TOKEN = /spaceship-embed:(\h{64})/.freeze
      TYPES = {
        'image/png' => ->(data) { data.start_with?("\x89PNG\r\n\x1A\n".b) },
        'image/jpeg' => ->(data) { data.start_with?("\xFF\xD8\xFF".b) },
        'image/svg+xml' => ->(data) { svg?(data) }
      }.freeze

      def self.svg?(data)
        doc = Nokogiri::XML(data.dup.force_encoding('UTF-8').scrub) { |config| config.strict.nonet }
        doc.root&.name == 'svg'
      rescue Nokogiri::XML::SyntaxError
        false
      end

      # The files referenced by digest: [path, type]
      def self.embeds
        @embeds ||= {}
      end

      # 'data:<type>;base64,...' of the file, or [nil, reason]
      def self.read(site, path, max_bytes: MAX_BYTES)
        file, type, reason = check(site, path, max_bytes)
        return [nil, reason] if reason

        [uri(file, type), nil]
      end

      # A reference to the file to put in an SVG ('spaceship-embed:<sha256>'),
      # or [nil, reason]
      def self.embed(site, path, max_bytes: MAX_BYTES)
        file, type, reason = check(site, path, max_bytes)
        return [nil, reason] if reason

        digest = Digest::SHA256.file(file).hexdigest
        embeds[digest] = [file, type]
        ["spaceship-embed:#{digest}", nil]
      end

      # The SVG with its references turned into data URIs
      def self.expand(svg)
        return svg unless svg.include?('spaceship-embed:')

        svg.gsub(TOKEN) { (entry = embeds[Regexp.last_match(1)]) ? uri(*entry) : '' }
      end

      # The size of the SVG once expanded
      def self.expanded_size(svg)
        svg.bytesize + svg.scan(TOKEN).sum do |(digest)|
          file, type = embeds[digest]
          file ? "data:#{type};base64,".bytesize + (4 * ((File.size(file) + 2) / 3)) - "spaceship-embed:#{digest}".bytesize : 0
        end
      end

      def self.uri(file, type)
        "data:#{type};base64,#{Base64.strict_encode64(File.binread(file))}"
      end

      # [file, type, nil] or [nil, nil, reason]
      def self.check(site, path, max_bytes)
        file = resolve(site, path)
        return [nil, nil, 'is not a file of the site'] if file.nil?
        return [nil, nil, "is larger than #{max_bytes / 1024} KB"] if File.size(file) > max_bytes

        data = File.binread(file)
        type = TYPES.find { |_, valid| valid.call(data) }&.first
        return [nil, nil, 'is not a PNG, JPEG or SVG image'] if type.nil?

        [file, type, nil]
      end

      # The real path of a site-relative path inside the site's source, or
      # nil: URLs, `..`, hidden files, files the site excludes and links
      # leading out of the source are refused
      def self.resolve(site, path, kind: :file?)
        return if !path.is_a?(String) || path.strip.empty? || path.match?(%r{\A[a-z][a-z0-9+.-]*:|\A//}i)

        path = path.strip.split(/[?#]/).first.to_s.sub(%r{\A/+}, '')
        parts = path.split(%r{[/\\]})
        return if parts.include?('..') || parts.any? { |part| part.start_with?('.') && part != '.' } || excluded?(site, path)

        source = File.realpath(site.source)
        file = File.expand_path(path, source)
        return unless File.public_send(kind, file)

        real = File.realpath(file)
        real.start_with?(File.join(source, '')) ? real : nil
      rescue SystemCallError
        nil
      end

      # Whether the site's `exclude` leaves the path out
      def self.excluded?(site, path)
        return false unless site.respond_to?(:exclude) && defined?(Jekyll::EntryFilter)

        filter = Jekyll::EntryFilter.new(site)
        parts = path.split('/')
        (1..parts.size).any? { |n| filter.excluded?(parts.first(n).join('/')) }
      end

      # The same for a folder of the site
      def self.resolve_dir(site, path)
        resolve(site, path, kind: :directory?)
      end
    end
  end
end
