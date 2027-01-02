# frozen_string_literal: true

require 'digest'

module Jekyll::Spaceship
  module Artwork
    # Colours, an angle and shapes drawn from a digest of the title: each
    # page gets its own look, the same in every build. Given a colour
    # (from_hex), the colours are drawn from it instead, and the angle and
    # shapes still from the title.
    module Seed
      def self.for(text)
        bytes = Digest::SHA256.digest(text.to_s).bytes
        hue = ((bytes[0] << 8) | bytes[1]) % 360
        # the second and third colours sit on both sides of the first
        shift = 24 + (bytes[2] % 36)
        {
          'hue' => hue,
          'angle' => ((bytes[3] << 8) | bytes[4]) % 360,
          'color' => hex(hue, 0.72, 0.58),
          'color2' => hex(hue + shift, 0.74, 0.52),
          'color3' => hex(hue - shift, 0.68, 0.64),
          'dark' => hex(hue, 0.48, 0.14),
          'shapes' => shapes(bytes)
        }
      end

      # The colours of a '#rgb' or '#rrggbb' colour, which is `color` as it
      # is: its neighbours keep its saturation and lightness
      def self.from_hex(color, text)
        bytes = Digest::SHA256.digest(text.to_s).bytes
        color = Color.normalize(color)
        hue, sat, light = Color.hsl(color)
        {
          'hue' => hue,
          'angle' => ((bytes[3] << 8) | bytes[4]) % 360,
          'color' => color,
          'color2' => Color.from_hsl(hue + 18, sat, light - 0.08),
          'color3' => Color.from_hsl(hue - 18, sat, light + 0.08),
          'dark' => Color.from_hsl(hue, [sat, 0.48].min, 0.14),
          'shapes' => shapes(bytes)
        }
      end

      def self.shapes(bytes)
        Array.new(3) do |i|
          x, y, r = bytes[5 + (i * 3), 3]
          { 'x' => (x / 255.0).round(3), 'y' => (y / 255.0).round(3), 'r' => (0.2 + (r / 255.0 * 0.4)).round(3) }
        end
      end

      # #rrggbb of a colour given as hue (degrees), saturation and lightness
      def self.hex(hue, sat, light)
        chroma = (1 - ((2 * light) - 1).abs) * sat
        h = (hue % 360) / 60.0
        x = chroma * (1 - ((h % 2) - 1).abs)
        rgb = [[chroma, x, 0], [x, chroma, 0], [0, chroma, x], [0, x, chroma], [x, 0, chroma], [chroma, 0, x]][h.floor]
        m = light - (chroma / 2)
        format('#%02x%02x%02x', *rgb.map { |v| ((v + m) * 255).round })
      end
    end
  end
end
