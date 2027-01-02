# frozen_string_literal: true

require 'cgi'

module Jekyll::Spaceship
  module Artwork
    # SVG templates rendered with Liquid: the built-in ones ship with the
    # gem, a site's own are files of the site. Every text value a template
    # gets is XML-escaped, so a title can't break the SVG; `raw` has them
    # unescaped, for filters, and `xml` escapes a result.
    module Templates
      # The source of an artwork's template: its `template` file in the
      # site. Raises for a file that can't be read.
      def self.source(site, spec)
        source = File.realpath(site.source)
        path = File.expand_path(spec['template'], source)
        raise Errno::ENOENT, spec['template'] unless File.file?(path)
        # no link leading out of the site
        raise Errno::ENOENT, spec['template'] unless File.realpath(path).start_with?(File.join(source, ''))

        File.read(path, encoding: 'UTF-8')
      end

      def self.builtin(name, style = Styles::DEFAULT)
        Styles.builtin_source(style, name)
      end

      def self.parse(source)
        Liquid::Template.parse(source, error_mode: :strict)
      end

      # The look of aurora, seeded: for a template rendered on its own
      def self.default_look
        style = Styles.builtin_settings(Styles::DEFAULT)
        { 'style' => Styles::DEFAULT, 'settings' => style, 'color' => 'seeded', 'palette' => style['palette'],
          'font_family' => ArtworkProcessor::FONT }
      end

      # What a template gets: the title (whole, in lines, as initials), the
      # site, the page's date, author, tags, categories, collection,
      # description and front matter (page), the artwork's size and layout,
      # the look (style, palette, font, the page's colours and the colours
      # reading on them), the site's logo and the page's image as data
      # URIs, and `show`: the parts the artwork shows (show.site...)
      def self.variables(title, spec, look = default_look, **data)
        look = default_look.merge(look)
        rtl = Look.rtl?(title)
        layout = Look.layout(spec['width'], spec['height'], look['settings'], rtl)
        wrap = spec['wrap'] || layout['wrap']
        lines = Wrap.lines(title, units: wrap, max_lines: spec['max_lines'])
        layout = layout.merge('wrap' => wrap, 'title_top' => Look.title_top(layout, spec['height'], lines.size))
        colors = Look.colors(title, look['color'], look['palette'], look['settings']['surface'])
        image = data[:image] && { 'href' => data[:image],
                                  'opacity' => Look.overlay(colors['surface'], colors['text_color']) }
        {
          'title' => title, 'lines' => lines, 'title_lines' => Look.title_lines(lines, layout, spec['width']),
          'initials' => Wrap.initials(title),
          'site' => data[:site] || {}, 'date' => data[:date], 'date_text' => data[:date_text] || Locale.date(data[:date], nil, nil),
          'author' => data[:author], 'tags' => data[:tags] || [], 'categories' => data[:categories] || [],
          'collection' => data[:collection], 'description' => data[:description], 'page' => data[:page] || {},
          'width' => spec['width'], 'height' => spec['height'], 'layout' => layout,
          'rtl' => rtl, 'dir' => rtl ? 'rtl' : 'ltr',
          'style' => look['style'], 'color_mode' => color_mode(look['color']), 'palette' => look['palette'], 'font_family' => look['font_family'],
          'logo' => data[:logo] && { 'href' => data[:logo] }, 'image' => image,
          'show' => Array(spec['show']).to_h { |part| [part, true] }
        }.merge(colors)
      end

      # seeded, brand or hex
      def self.color_mode(color)
        Look::COLOR_MODES.include?(color) ? color : 'hex'
      end

      # The SVG of a template (source or parsed) with the variables;
      # Liquid errors are raised. site: for Jekyll's filters.
      # The values are XML-escaped; `raw` holds them as they are, for
      # filters (`{{ raw.title | upcase | xml }}`).
      def self.render(template, variables, site: nil)
        template = parse(template) if template.is_a?(String)
        options = site ? { filters: [Jekyll::Filters, Filters], registers: { site: site } } : { filters: [Filters] }
        raw = variables.reject { |key, _| key == 'raw' }
        template.render!(escape(raw).merge('raw' => raw), options)
      end

      # Liquid filters of artwork templates
      module Filters
        # The text XML-escaped, to put raw text in an SVG
        def xml(input)
          CGI.escapeHTML(input.to_s)
        end
        alias escape_xml xml
      end

      def self.escape(value)
        case value
        when String then CGI.escapeHTML(value)
        when Hash then value.transform_values { |v| escape(v) }
        when Array then value.map { |v| escape(v) }
        else value
        end
      end
    end
  end
end
