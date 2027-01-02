# frozen_string_literal: true

require 'base64'

module Jekyll::Spaceship
  module Artwork
    # Images of the site embedded in an artwork as data URIs: a file of the
    # site's source only (never a URL, never a path or link out of it), of
    # a known type checked by its content, up to a size.
    module DataUri
      MAX_BYTES = 5 * 1024 * 1024
      TYPES = {
        'image/png' => ->(data) { data.start_with?("\x89PNG\r\n\x1A\n".b) },
        'image/jpeg' => ->(data) { data.start_with?("\xFF\xD8\xFF".b) },
        'image/svg+xml' => ->(data) { data.byteslice(0, 4096).to_s.dup.force_encoding('UTF-8').scrub.match?(/<svg\b/) }
      }.freeze

      # 'data:<type>;base64,...' of the file, or [nil, reason]
      def self.read(site, path, max_bytes: MAX_BYTES)
        file = resolve(site, path)
        return [nil, 'is not a file of the site'] if file.nil?
        return [nil, "is larger than #{max_bytes / 1024} KB"] if File.size(file) > max_bytes

        data = File.binread(file)
        type = TYPES.find { |_, check| check.call(data) }&.first
        return [nil, 'is not a PNG, JPEG or SVG image'] if type.nil?

        ["data:#{type};base64,#{Base64.strict_encode64(data)}", nil]
      end

      # The real path of a site-relative path inside the site's source, or
      # nil: URLs, `..`, and links leading out of the source are refused
      def self.resolve(site, path, kind: :file?)
        return if !path.is_a?(String) || path.strip.empty? || path.match?(%r{\A[a-z][a-z0-9+.-]*:|\A//}i)

        path = path.strip.split(/[?#]/).first.to_s
        return if path.split(%r{[/\\]}).include?('..')

        source = File.realpath(site.source)
        file = File.expand_path(path.sub(%r{\A/+}, ''), source)
        return unless File.public_send(kind, file)

        real = File.realpath(file)
        real.start_with?(File.join(source, '')) ? real : nil
      rescue SystemCallError
        nil
      end

      # The same for a folder of the site
      def self.resolve_dir(site, path)
        resolve(site, path, kind: :directory?)
      end
    end
  end
end
