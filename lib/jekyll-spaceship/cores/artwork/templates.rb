# frozen_string_literal: true

require 'cgi'

module Jekyll::Spaceship
  module Artwork
    # SVG templates rendered with Liquid: the built-in ones ship with the
    # gem, a site's own are files of the site. Every text value a template
    # gets is XML-escaped, so a title can't break the SVG.
    module Templates
      DIR = File.expand_path('../../assets/artwork', __dir__)

      def self.builtin(name)
        File.read(File.join(DIR, "#{name}.svg.liquid"))
      end

      # The source of an artwork's template: its `template` file in the
      # site, else the built-in one. Raises for a file that can't be read.
      def self.source(site, name, spec)
        return builtin(name) if spec['template'].nil?

        path = File.expand_path(spec['template'], site.source)
        raise Errno::ENOENT, spec['template'] unless path.start_with?(File.join(site.source, '')) && File.file?(path)

        File.read(path, encoding: 'UTF-8')
      end

      def self.parse(source)
        Liquid::Template.parse(source, error_mode: :strict)
      end

      # What a template gets: the title (whole, in lines, as initials), the
      # site, the page's date, author and tags, the artwork's size, the
      # palette and font, the colours seeded by the title, and `show`: the
      # parts the artwork shows (show.site, show.date...)
      def self.variables(title, spec, settings, site: {}, date: nil, author: nil, tags: [])
        {
          'title' => title,
          'lines' => Wrap.lines(title, units: spec['wrap'], max_lines: spec['max_lines']),
          'initials' => Wrap.initials(title),
          'site' => site,
          'date' => date,
          'author' => author,
          'tags' => tags,
          'width' => spec['width'],
          'height' => spec['height'],
          'palette' => settings['palette'],
          'font_family' => settings['font_family'],
          'seed' => Seed.for(title),
          'show' => Array(spec['show']).to_h { |part| [part, true] }
        }
      end

      # The SVG of a template (source or parsed) with the variables;
      # Liquid errors are raised. site: for Jekyll's filters.
      def self.render(template, variables, site: nil)
        template = parse(template) if template.is_a?(String)
        options = site ? { filters: [Jekyll::Filters], registers: { site: site } } : {}
        template.render!(escape(variables), options)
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
