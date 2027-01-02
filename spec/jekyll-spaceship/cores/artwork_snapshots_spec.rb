# frozen_string_literal: true

require 'nokogiri'

# Golden SVGs of every built-in style for a fixed page: a change to a
# template or to the values it gets shows here. Regenerate them, after
# looking at the change, with UPDATE_ARTWORK_SNAPSHOTS=1.
RSpec.describe 'artwork snapshots' do
  templates = Jekyll::Spaceship::Artwork::Templates
  styles = Jekyll::Spaceship::Artwork::Styles
  dir = File.expand_path('../../fixtures/artwork/snapshots', __dir__)
  sizes = { 'card' => [1200, 630], 'background' => [1920, 1080], 'thumbnail' => [400, 400] }

  def self.look(styles, name)
    settings = styles.builtin_settings('aurora').merge(styles.builtin_settings(name)) do |key, a, b|
      key == 'palette' ? a.merge(b) : b
    end
    { 'style' => name, 'settings' => settings, 'color' => 'seeded', 'palette' => settings['palette'],
      'font_family' => Jekyll::Spaceship::ArtworkProcessor::FONT }
  end

  styles::BUILTIN.product(sizes.keys).each do |style, artwork|
    it "draws #{style} #{artwork} as before" do
      width, height = sizes[artwork]
      spec = { 'width' => width, 'height' => height, 'max_lines' => 3, 'show' => %w[site date] }
      vars = templates.variables('Building a fast static site with Jekyll', spec, self.class.look(styles, style),
                                 site: { 'title' => 'My blog' }, date: Time.utc(2024, 3, 9), author: 'Ann',
                                 tags: %w[jekyll ruby])
      svg = templates.render(templates.builtin(artwork, style), vars)
      file = File.join(dir, "#{style}-#{artwork}.svg")
      File.write(file, svg) if ENV['UPDATE_ARTWORK_SNAPSHOTS'] == '1'
      expect(svg).to eq(File.read(file))
    end
  end
end

# Every built-in card keeps its text and logo inside the centre safe area
# link previews crop to (about 1000x500 of 1200x630), at any size.
RSpec.describe 'artwork safe area' do
  templates = Jekyll::Spaceship::Artwork::Templates
  styles = Jekyll::Spaceship::Artwork::Styles
  logo = 'data:image/svg+xml;base64,PHN2Zy8+'

  [[1200, 630], [1080, 1080], [1080, 1920], [1500, 500], [400, 400]].each do |width, height|
    styles::BUILTIN.each do |style|
      it "keeps #{style}'s card at #{width}x#{height} inside it" do
        safe = [width * 100 / 1200.0, height * 65 / 630.0, width * 1100 / 1200.0, height * 565 / 630.0]
        [['Building a fast static site with Jekyll', nil], ['Hi', logo], ['كيف تبني مدونة سريعة باستخدام جيكل', logo],
         ['WWWWW MMMMM WWWWW MMMMM WWWWW MMMMM WWWWW', nil]].each do |title, image|
          spec = { 'width' => width, 'height' => height, 'max_lines' => 3, 'show' => %w[site date author tags] }
          settings = styles.builtin_settings('aurora').merge(styles.builtin_settings(style)) { |k, a, b| k == 'palette' ? a.merge(b) : b }
          look = { 'style' => style, 'settings' => settings, 'color' => 'seeded', 'palette' => settings['palette'],
                   'font_family' => 'sans-serif' }
          vars = templates.variables(title, spec, look, site: { 'title' => 'My blog' }, date: Time.utc(2024, 3, 9),
                                                        author: 'Ann', tags: %w[a b], logo: image)
          doc = Nokogiri::XML(templates.render(templates.builtin('card', style), vars))
          boxes(doc, vars, settings).each do |name, left, top, right, bottom|
            expect(left).to be >= safe[0] - 0.5, "#{style} #{title} #{name} left #{left}"
            expect(right).to be <= safe[2] + 0.5, "#{style} #{title} #{name} right #{right}"
            expect(top).to be >= safe[1] - 0.5, "#{style} #{title} #{name} top #{top}"
            expect(bottom).to be <= safe[3] + 0.5, "#{style} #{title} #{name} bottom #{bottom}"
          end
        end
      end
    end
  end

  # [name, left, top, right, bottom] of the texts and images, their width
  # estimated as wrapping does (or their textLength)
  def boxes(doc, vars, settings)
    wrap = Jekyll::Spaceship::Artwork::Wrap
    char = settings['char_width']
    doc.css('image').reject { |node| node['x'].nil? }.map do |node|
      x, y, w, h = %w[x y width height].map { |key| node[key].to_f }
      ['logo', x, y, x + w, y + h]
    end + doc.css('text').flat_map do |text|
      size = text['font-size'].to_f
      anchor = text['text-anchor'] || 'start'
      rtl = text['direction'] == 'rtl'
      nodes = text.css('tspan').empty? ? [text] : text.css('tspan')
      nodes.map do |node|
        x = node['x'].to_f
        y = node['y'].to_f
        width = node['textLength']&.to_f || (wrap.width(node.text.strip) * size * char)
        right_aligned = (anchor == 'end') ^ rtl
        left = right_aligned ? x - width : x
        [node.text.strip, left, y - (size * 0.8), left + width, y + (size * 0.2)]
      end
    end
  end
end
