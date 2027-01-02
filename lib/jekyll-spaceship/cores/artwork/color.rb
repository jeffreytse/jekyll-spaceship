# frozen_string_literal: true

module Jekyll::Spaceship
  module Artwork
    # Colours as '#rrggbb': parsing, HSL, and WCAG contrast, so a style
    # can put text on any colour and keep it readable.
    module Color
      HEX = /\A#(?:\h{3}|\h{6})\z/.freeze
      WHITE = '#ffffff'
      BLACK = '#000000'
      # dark text where white doesn't read
      INK = '#0f172a'
      # WCAG AA: body text, and large text or shapes
      TEXT = 4.5
      LARGE = 3.0

      def self.hex?(value)
        value.is_a?(String) && value.match?(HEX)
      end

      # '#rrggbb', lower case, of '#rgb' or '#rrggbb'
      def self.normalize(hex)
        hex = hex.downcase
        hex.size == 4 ? "##{hex[1..].chars.map { |c| c * 2 }.join}" : hex
      end

      def self.rgb(hex)
        normalize(hex)[1..].scan(/../).map { |c| c.to_i(16) }
      end

      def self.from_rgb(rgb)
        format('#%02x%02x%02x', *rgb.map { |v| v.round.clamp(0, 255) })
      end

      # [hue (degrees), saturation, lightness] (0 to 1)
      def self.hsl(hex)
        r, g, b = rgb(hex).map { |v| v / 255.0 }
        max, min = [r, g, b].minmax.reverse
        light = (max + min) / 2
        return [0, 0.0, light] if max == min

        delta = max - min
        sat = light > 0.5 ? delta / (2 - max - min) : delta / (max + min)
        hue = case max
              when r then ((g - b) / delta) + (g < b ? 6 : 0)
              when g then ((b - r) / delta) + 2
              else ((r - g) / delta) + 4
              end
        [(hue * 60).round % 360, sat, light]
      end

      # '#rrggbb' of hue (degrees), saturation and lightness
      def self.from_hsl(hue, sat, light)
        sat = sat.clamp(0.0, 1.0)
        light = light.clamp(0.0, 1.0)
        chroma = (1 - ((2 * light) - 1).abs) * sat
        h = (hue % 360) / 60.0
        x = chroma * (1 - ((h % 2) - 1).abs)
        rgb = [[chroma, x, 0], [x, chroma, 0], [0, chroma, x], [0, x, chroma], [x, 0, chroma], [chroma, 0, x]][h.floor]
        m = light - (chroma / 2)
        format('#%02x%02x%02x', *rgb.map { |v| ((v + m) * 255).round })
      end

      def self.luminance(hex)
        r, g, b = rgb(hex).map do |v|
          v /= 255.0
          v <= 0.03928 ? v / 12.92 : ((v + 0.055) / 1.055)**2.4
        end
        (0.2126 * r) + (0.7152 * g) + (0.0722 * b)
      end

      # The WCAG contrast ratio of two colours, from 1 to 21
      def self.contrast(one, two)
        a, b = [luminance(one), luminance(two)].minmax
        (b + 0.05) / (a + 0.05)
      end

      # a and b mixed: share 0 is a, 1 is b
      def self.mix(one, two, share)
        from_rgb(rgb(one).zip(rgb(two)).map { |x, y| x + ((y - x) * share) })
      end

      # The text colour for a surface: the preferred one when it reads
      # (ratio), else white or dark ink, whichever reads best
      def self.text(surface, preferred = nil, ratio: TEXT)
        return normalize(preferred) if hex?(preferred) && contrast(preferred, surface) >= ratio

        [WHITE, INK, BLACK].max_by { |c| contrast(c, surface) + (c == BLACK ? -0.5 : 0) }.then do |best|
          contrast(best, surface) >= ratio ? best : [WHITE, BLACK].max_by { |c| contrast(c, surface) }
        end
      end

      # The colour, lighter or darker, until it reaches the ratio against
      # another (its own hue and saturation kept)
      def self.against(hex, other, ratio)
        hex = normalize(hex)
        return hex if contrast(hex, other) >= ratio

        hue, sat, light = hsl(hex)
        step = luminance(other) > 0.18 ? -0.01 : 0.01
        100.times do
          light += step
          candidate = from_hsl(hue, sat, light)
          return candidate if contrast(candidate, other) >= ratio || !light.between?(0, 1)
        end
        text(other, ratio: ratio)
      end

      # The first colour, shifted away from the second by `amount` of
      # lightness: a second shade of a surface that keeps its text readable
      def self.away(hex, from, amount)
        hue, sat, light = hsl(hex)
        from_hsl(hue, sat, luminance(from) > luminance(hex) ? light - amount : light + amount)
      end
    end
  end
end
