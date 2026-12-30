# frozen_string_literal: true

module Jekyll::Spaceship
  module Paginate
    # The built-in list of generated pages (pages defined in config, and
    # group pages) that have no layout to show their items:
    #
    # - a layout that exists, the site's or the theme's, is always used;
    # - with no layout given, the site's `default` layout shows the
    #   page's content followed by the built-in list;
    # - when the layout asked for doesn't exist, or none is given and
    #   there is no `default`, a built-in page (Builtin) shows them.
    #
    # The list is accessible markup: a section with a heading, an ordered
    # list of the items (linked title, date, excerpt) or of the groups with
    # their counts, then {% pagination %}. PaginateProcessor adds its
    # styles. The list is marked `data-paginate-items`, for the `more`
    # styles of {% pagination %} (More).
    module Layouts
      NAME = 'spaceship-paginate'
      MARK = 'data-spaceship="paginate-list"'

      ITEMS = '<ol class="spaceship-list-items" data-paginate-items>{% for item in paginator.items %}<li class="spaceship-list-item">' \
              '<article><h2 class="spaceship-list-item-title"><a href="{{ item.url | relative_url }}">' \
              '{{ item.title | default: item.url | escape }}</a></h2>{% if item.date %}' \
              '<time class="spaceship-list-date" datetime="{{ item.date | date_to_xmlschema }}">' \
              '{{ item.date | date: "%Y-%m-%d" }}</time>{% endif %}{% if item.excerpt %}' \
              '<div class="spaceship-list-excerpt">{{ item.excerpt }}</div>{% endif %}</article></li>{% endfor %}</ol>'

      GROUPS = '<ol class="spaceship-list-groups" data-paginate-items>{% for group in paginator.items %}<li class="spaceship-list-group">' \
               '<a href="{{ group.url | relative_url }}">{{ group.name | escape }}</a> ' \
               '<span class="spaceship-list-count">{{ group.count }}<span class="spaceship-list-sr">' \
               '{% if group.count == 1 %} item{% else %} items{% endif %}</span></span></li>{% endfor %}</ol>'

      DOCUMENT = <<~HTML
        <!DOCTYPE html>
        <html lang="{{ page.lang | default: site.lang | default: 'en' }}" class="spaceship-page">
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <title>{{ page.title | default: site.title | escape }}</title>
        </head>
        <body>
        <main>
        {{ content }}
        </main>
        </body>
        </html>
      HTML

      def self.list(overview)
        "<section class=\"spaceship-list\" #{MARK} aria-labelledby=\"spaceship-list-title\">\n" \
          "<h1 id=\"spaceship-list-title\" class=\"spaceship-list-title\">{{ page.title | escape }}</h1>\n" \
          "#{overview ? GROUPS : ITEMS}\n{% pagination %}\n</section>"
      end

      # The built-in page, for pages without a layout
      def self.register(site)
        site.layouts[NAME] = Builtin.new(site)
      end

      # page: a generated page; asked: the layout it asks for (or nil);
      # overview: it lists groups
      def self.apply(page, asked, overview, site)
        return if !asked.nil? && site.layouts.key?(asked)

        page.data['layout'] = asked.nil? && site.layouts.key?('default') ? 'default' : NAME
        page.content = "#{page.content.to_s.rstrip}\n\n#{list(overview)}\n".lstrip
      end

      # A layout that isn't a file
      class Builtin < Jekyll::Layout
        def initialize(site)
          @site = site
          @base = site.source
          @name = "#{NAME}.html"
          @path = site.in_source_dir('_layouts', @name)
          @relative_path = "_layouts/#{@name}"
          self.data = {}
          process(@name)
          self.content = DOCUMENT
        end
      end
    end
  end
end
