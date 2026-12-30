# frozen_string_literal: true

module Jekyll::Spaceship
  module Paginate
    # {% pagination %}: the navigation of the page's `paginator`, with
    # either config.
    #
    #   {% pagination window: 1, ends: false, previous: "Newer", next: page.older %}
    #   {% pagination style: more %}       # a style's name needs no quotes
    #
    # Options (Navigation::DEFAULTS), each from the first that sets it:
    # the tag's arguments, labels in `_data/pagination.yml` (per language
    # under the page's or site's `lang`, or for every language), then
    # `navigation:` in the paginate-processor config.
    class Tag < Liquid::Tag
      include TagHelpers

      def initialize(name, markup, tokens)
        super
        read_arguments(markup, Navigation::DEFAULTS.keys)
      end

      def render(context)
        site = context.registers[:site]
        page = context.registers[:page]
        return '' if site.nil? || page.nil?

        pager = Paginate.pager_at(site, page['url'])
        return '' if pager.nil? || pager.links.nil?

        options = style(defaults.merge(data_labels(site, page, Navigation::LABELS)).merge(arguments(context)))
        base = site.config['baseurl'].to_s
        Navigation.render(pager.page, pager.total_pages.to_i, ->(num) { File.join('/', base, pager.link(num)) },
                          options, counts(pager))
      end

      private

      def style(options)
        value = options['style']
        return options if value.nil? || Navigation::STYLES.include?(value.to_s)

        # once per tag and value, not on every page
        @warned ||= {}
        unless @warned[value.to_s]
          @warned[value.to_s] = true
          Logger.new('PaginateProcessor').warn "{% pagination %}: unknown style `#{value}` shows the page links " \
                                               "(styles: #{Navigation::STYLES.join(', ')})"
        end
        options.merge('style' => 'pages')
      end

      # Items shown through this page, and in all
      def counts(pager)
        total = pager['total_posts'].to_i
        shown = if pager.respond_to?(:items_through)
                  pager.items_through
                else
                  [pager.page * pager['per_page'].to_i, total].min
                end
        { shown: shown, total: total }
      end

      # a style's name is itself, not a variable
      def argument(key, value)
        key == 'style' && Navigation::STYLES.include?(value) ? value : super
      end

      def defaults
        navigation = Paginate.processor&.config&.fetch('navigation', nil)
        navigation.is_a?(Hash) ? navigation : {}
      end
    end

    Liquid::Template.register_tag('pagination', Tag)
  end
end
