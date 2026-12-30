# frozen_string_literal: true

module Jekyll::Spaceship
  module Paginate
    # {% list_nav %}: an item's place in one of its lists (Lists),
    # with links to the items before and after it.
    #
    #   {% list_nav %}                   # the item's only list
    #   {% list_nav guide %}             # the list named guide
    #   {% list_nav page.series, previous: "Back" %}
    #
    # Options (DEFAULTS), each from the first that sets it: the tag's
    # arguments, then `list_nav:` in `_data/pagination.yml` (per language
    # under the page's or site's `lang`, or for every language).
    # PaginateProcessor adds its styles (Styles).
    module ListNav
      extend TagHelpers::Escape

      MARK = Marks::LIST_NAV

      DEFAULTS = {
        'class' => 'list-nav',
        # the aria-label of the nav
        'label' => ':title',
        # :index, :total and :title (a link to the list)
        'position' => 'Part :index of :total in :title',
        'previous' => 'Previous',
        'next' => 'Next'
      }.freeze

      LABELS = (DEFAULTS.keys - ['class']).freeze

      # place: an entry of `page.lists`; link: a URL with the baseurl
      def self.render(place, options, link)
        o = DEFAULTS.merge(options)
        p = h(o['class'])
        title = h(place['title'])
        values = { 'index' => h(place['index']), 'total' => h(place['total']),
                   'title' => %(<a href="#{h(link.call(place['url']))}">#{title}</a>) }
        position = h(o['position']).gsub(/:(index|total|title)\b/) { values[Regexp.last_match(1)] }
        label = h(o['label']).gsub(/:title\b/, title)
        steps = [step(p, 'previous', 'prev', place['previous'], o, link), step(p, 'next', 'next', place['next'], o, link)]
        %(<nav class="#{p}" aria-label="#{label}" #{MARK}><p class="#{p}-position">#{position}</p>) +
          %(<ul class="#{p}-list">#{steps.compact.join}</ul></nav>)
      end

      def self.step(p, name, rel, item, options, link)
        return nil if item.nil?

        %(<li class="#{p}-item #{p}-#{name}"><a class="#{p}-link" href="#{h(link.call(item['url']))}" rel="#{rel}">) +
          %(<span class="#{p}-label">#{h(options[name])}</span> <span class="#{p}-title">#{h(item['title'])}</span></a></li>)
      end

      private_class_method :step

      # The Liquid tag
      class Tag < Liquid::Tag
        include TagHelpers

        def initialize(name, markup, tokens)
          super
          token = markup[/\A\s*(#{Liquid::QuotedFragment})/o, 1]
          token = nil if token&.end_with?(':')
          @name = token
          @list = token && Liquid::Expression.parse(token)
          read_arguments(markup, DEFAULTS.keys)
        end

        def render(context)
          site = context.registers[:site]
          page = context.registers[:page]
          return '' if site.nil? || page.nil?

          place = place(page['lists'], context)
          return '' unless place.is_a?(Hash) && place['url']

          base = site.config['baseurl'].to_s
          options = data_labels(site, page, LABELS, 'list_nav').merge(arguments(context))
          ListNav.render(place, options, ->(url) { File.join('/', base, url.to_s) })
        end

        private

        # The list named, or the item's only list
        def place(lists, context)
          return nil unless lists.is_a?(Hash)
          return lists.size == 1 ? lists.values.first : nil if @list.nil?

          name = context.evaluate(@list)
          # a bare word names a list unless it is a Liquid value
          name = @name if name.nil? && @name.match?(/\A[^'"]/)
          lists[name.to_s]
        end
      end
    end

    Liquid::Template.register_tag('list_nav', ListNav::Tag)
  end
end
