# frozen_string_literal: true

module Jekyll::Spaceship
  module Artwork
    # How an artwork of a page looks: its style, colour, palette and font,
    # each taken from, lowest to highest, the style's defaults, the
    # processor's settings, the artwork's, the first matching rule, the
    # page's `artwork:` and the page's `artwork: { <name>: ... }`; then the
    # colours a template uses, chosen so text reads on them.
    module Look
      SETTINGS = %w[style color palette font_family].freeze
      COLOR_MODES = %w[seeded brand].freeze
      MATCHES = %w[collections categories tags layouts path].freeze

      def self.color?(value)
        COLOR_MODES.include?(value) || Color.hex?(value)
      end

      # The first rule matching the page, or nil
      def self.rule(rules, doc, label)
        data = doc.data
        rules.find do |rule|
          MATCHES.all? do |key|
            next true unless rule.key?(key)

            case key
            when 'collections' then rule[key].include?(label)
            when 'layouts' then rule[key].include?(data['layout'].to_s)
            when 'path' then File.fnmatch?(rule[key], relative_path(doc), File::FNM_PATHNAME | File::FNM_EXTGLOB)
            else !(rule[key] & Array(data[key]).map(&:to_s)).empty?
            end
          end
        end
      end

      def self.relative_path(doc)
        path = doc.respond_to?(:relative_path) ? doc.relative_path : doc.path
        path.to_s.sub(%r{\A/+}, '')
      end

      # The settings layers of an artwork of a page, lowest first
      def self.layers(settings, spec, rule, front, name)
        own = front[name].is_a?(Hash) ? front[name] : {}
        [settings, spec, rule || {}, front, own].map { |layer| layer.slice(*SETTINGS) }
      end

      # { style, color, palette, font_family } of the layers; style: the
      # style's defaults (Styles#settings) once the style is known
      def self.settings(layers, style_defaults)
        top = ->(key) { layers.reverse.map { |layer| layer[key] }.compact.first }
        palette = layers.map { |layer| layer['palette'] }.grep(Hash)
                        .reduce(style_defaults['palette'].dup) { |result, more| result.merge(more) }
        { 'color' => top.call('color') || 'seeded', 'palette' => palette,
          'font_family' => top.call('font_family') || style_defaults['font_family'] }
      end

      # The colours of the artwork: seed (the page's colours), surface (what
      # the title sits on) and its second shade, text_color and
      # muted_color reading on it, on_color reading on seed.color (large
      # type), mark_color (shapes seen on the surface) and tint
      def self.colors(title, color, palette, surface_kind)
        seeded = color == 'seeded'
        seed = seeded ? Seed.for(title) : Seed.from_hex(color == 'brand' ? palette['accent'] : color, title)
        surface = if surface_kind == 'color'
                    # a seeded colour is darkened until white type reads; a
                    # brand colour is kept as it is, and the text follows it
                    seeded ? Color.against(seed['color'], Color::WHITE, Color::TEXT) : seed['color']
                  else
                    Color.normalize(palette['background'])
                  end
        text = Color.text(surface, palette['foreground'])
        {
          'seed' => seed, 'surface' => surface, 'surface2' => Color.away(surface, text, 0.07),
          'text_color' => text, 'muted_color' => muted(text, surface),
          'on_color' => Color.contrast(Color::WHITE, seed['color']) >= Color::LARGE ? '#fff' : Color::INK,
          'mark_color' => Color.against(seed['color'], surface, Color::LARGE),
          'tint' => tint(surface, seed['color'], text)
        }
      end

      # The text colour faded toward the surface, as far as it still reads
      def self.muted(text, surface)
        [0.45, 0.35, 0.25, 0.15].each do |share|
          color = Color.mix(text, surface, share)
          return color if Color.contrast(color, surface) >= Color::TEXT
        end
        text
      end

      # The surface with a little of the page's colour, text still reading
      def self.tint(surface, color, text)
        [0.14, 0.1, 0.06, 0.03].each do |share|
          tint = Color.mix(surface, color, share)
          return tint if Color.contrast(text, tint) >= Color::TEXT
        end
        surface
      end

      # The least opacity of the surface over a page's image (any colours)
      # that keeps the text reading
      def self.overlay(surface, text)
        (78..100).step(2).map { |v| v / 100.0 }.find do |opacity|
          [Color::WHITE, Color::BLACK].all? do |extreme|
            Color.contrast(text, Color.mix(extreme, surface, opacity)) >= Color::TEXT
          end
        end || 1.0
      end

      RTL = /[\p{Arabic}\p{Hebrew}\p{Syriac}\p{Thaana}\p{Nko}]/.freeze

      # Whether a text reads right to left: its first letter does
      def self.rtl?(text)
        letter = text.to_s[/\p{L}/]
        !letter.nil? && letter.match?(RTL)
      end

      # Safe margins of link previews cropping the card to its centre
      # (about 1000x500 of 1200x630): 8.3% of the width, 10.3% of the height
      SAFE_X = 100 / 1200.0
      SAFE_Y = 65 / 630.0

      # Sizes of a layout at the artwork's size: a 1200x630 design scaled
      # to fit (scale; a square or tall artwork scales to 900 wide), the
      # safe area (pad, pad_y; top, bottom), the site line's and the date's
      # baselines (head_y, meta_y), the title's size, line height, wrap
      # width and first baseline (vertically centred), and where text
      # starts and ends (mirrored for right-to-left)
      def self.layout(width, height, style, rtl)
        # square and tall artworks have room for larger type
        scale = [width / (height >= width * 0.75 ? 900.0 : 1200.0), height / 630.0].min
        pad = (width * SAFE_X).round
        pad_y = (height * SAFE_Y).round
        size = (style['title_size'] * scale).round
        {
          'scale' => scale, 'pad' => pad, 'pad_y' => pad_y, 'top' => pad_y, 'bottom' => height - pad_y,
          'head_y' => pad_y + (28 * scale).round, 'meta_y' => height - pad_y - (6 * scale).round,
          'title_size' => size, 'line_height' => (style['line_height'] * scale).round,
          'wrap' => [((width - (2 * pad)) / (size * (style['char_width'] || 0.68))).floor, 4].max,
          'x' => rtl ? width - pad : pad, 'end_x' => rtl ? pad : width - pad,
          'min' => [width, height].min, 'rtl' => rtl
        }
      end

      # The title's lines as { text, fit_width }: fit_width, the width
      # available, is given to a line that may not fit it (its estimated
      # width over 92% of it), for textLength to squeeze it with any font
      def self.title_lines(lines, layout, width)
        available = width - (2 * layout['pad'])
        lines.map do |line|
          fit = Wrap.ems(line) * layout['title_size'] > available * 0.92
          { 'text' => line, 'fit_width' => fit ? available : nil }
        end
      end

      # The first baseline of n lines, centred about 55% down
      def self.title_top(layout, height, lines)
        (height * 0.5508).round - ((lines - 1) * layout['line_height'] / 2)
      end
    end
  end
end
