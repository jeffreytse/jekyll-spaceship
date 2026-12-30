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
      PROCESSOR = 'Jekyll::Spaceship::PaginateProcessor'

      def initialize(name, markup, tokens)
        super
        @arguments = {}
        markup.scan(Liquid::TagAttributes) do |key, value|
          @arguments[key] = key == 'style' && Navigation::STYLES.include?(value) ? value : Liquid::Expression.parse(value)
        end
        unknown = @arguments.keys - Navigation::DEFAULTS.keys
        Logger.new('PaginateProcessor').warn "{% pagination %}: unknown option `#{unknown.join('`, `')}` is ignored" unless unknown.empty?
      end

      def render(context)
        site = context.registers[:site]
        page = context.registers[:page]
        return '' if site.nil? || page.nil?

        pager = Paginate.pager_at(site, page['url'])
        return '' if pager.nil? || pager.links.nil?

        options = style(defaults(site).merge(labels(site, page)).merge(arguments(context)))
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

      def defaults(_site)
        processor = Manager.processors.find { |p| p.class.name == PROCESSOR }
        navigation = processor&.config&.fetch('navigation', nil)
        navigation.is_a?(Hash) ? navigation : {}
      end

      def labels(site, page)
        data = site.data['pagination']
        return {} unless data.is_a?(Hash)

        lang = page['lang'] || site.config['lang']
        own = lang && data[lang.to_s].is_a?(Hash) ? data[lang.to_s] : {}
        data.merge(own).select { |key, value| Navigation::LABELS.include?(key) && value.is_a?(String) }
      end

      def arguments(context)
        @arguments.transform_values { |value| context.evaluate(value) }.reject { |_, value| value.nil? }
      end
    end

    Liquid::Template.register_tag('pagination', Tag)
  end
end
