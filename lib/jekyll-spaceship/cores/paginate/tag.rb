# frozen_string_literal: true

module Jekyll::Spaceship
  module Paginate
    # {% pagination %}: the navigation of the page's `paginator`, with
    # either config.
    #
    #   {% pagination window: 1, ends: false, previous: "Newer", next: page.older %}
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
          @arguments[key] = Liquid::Expression.parse(value)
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

        options = defaults(site).merge(labels(site, page)).merge(arguments(context))
        base = site.config['baseurl'].to_s
        Navigation.render(pager.page, pager.total_pages.to_i, ->(num) { File.join('/', base, pager.link(num)) }, options)
      end

      private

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
