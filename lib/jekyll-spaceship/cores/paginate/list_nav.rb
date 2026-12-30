# frozen_string_literal: true

require 'cgi'

module Jekyll::Spaceship
  module Paginate
    # {% list_nav %}: an item's place in one of its lists (Neighbours),
    # with links to the items before and after it.
    #
    #   {% list_nav %}                   # the item's only list
    #   {% list_nav guide %}             # the list named guide
    #   {% list_nav page.series, previous: "Back" %}
    #
    # Options (DEFAULTS), each from the first that sets it: the tag's
    # arguments, then `list_nav:` in `_data/pagination.yml` (per language
    # under the page's or site's `lang`, or for every language).
    # PaginateProcessor adds its styles.
    module ListNav
      MARK = 'data-spaceship="list-nav"'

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

      # The styles of navs with class `p`; light: and dark: the colours of
      # {% pagination %}; dark: :on, :auto or :off
      def self.css(p, dark, light, dark_colors)
        colors = ->(values) { values.map { |name, value| "--#{p}-#{name}:#{value};" }.join }
        dark_rule = ".#{p}{#{colors.call(dark_colors)}background:#0d1117;padding:.25rem .5rem;border-radius:.5em}"
        dark_css = { on: dark_rule, auto: "@media (prefers-color-scheme:dark){#{dark_rule}}" }.fetch(dark, '')
        ".#{p}{#{colors.call(light).chomp(';')};margin:1.5rem 0}#{dark_css}" \
          ".#{p}-position{margin:0 0 .5rem;color:var(--#{p}-muted)}" \
          ".#{p}-position a{color:var(--#{p}-color)}" \
          ".#{p}-list{display:flex;flex-wrap:wrap;justify-content:space-between;gap:.5rem;list-style:none;margin:0;padding:0}" \
          ".#{p}-item{margin:0;max-width:100%}.#{p}-next{margin-left:auto;text-align:right}" \
          ".#{p}-link{display:inline-flex;flex-direction:column;justify-content:center;box-sizing:border-box;" \
          "min-height:2.75em;padding:.25em .75em;border:1px solid var(--#{p}-border);border-radius:.375em;" \
          "line-height:1.4;text-decoration:none;color:var(--#{p}-color)}" \
          ".#{p}-label{font-size:.875em;color:var(--#{p}-muted)}" \
          "a.#{p}-link:hover,a.#{p}-link:focus-visible{background:var(--#{p}-hover)}" \
          "a.#{p}-link:focus-visible,.#{p}-position a:focus-visible{outline:2px solid var(--#{p}-accent);outline-offset:2px}"
      end

      def self.h(value)
        CGI.escapeHTML(value.to_s)
      end

      private_class_method :step, :h

      # The Liquid tag
      class Tag < Liquid::Tag
        def initialize(name, markup, tokens)
          super
          token = markup[/\A\s*(#{Liquid::QuotedFragment})/o, 1]
          token = nil if token&.end_with?(':')
          @name = token
          @list = token && Liquid::Expression.parse(token)
          @arguments = {}
          markup.scan(Liquid::TagAttributes) { |key, value| @arguments[key] = Liquid::Expression.parse(value) }
          unknown = @arguments.keys - DEFAULTS.keys
          Logger.new('PaginateProcessor').warn "{% list_nav %}: unknown option `#{unknown.join('`, `')}` is ignored" unless unknown.empty?
        end

        def render(context)
          site = context.registers[:site]
          page = context.registers[:page]
          return '' if site.nil? || page.nil?

          place = place(page['lists'], context)
          return '' unless place.is_a?(Hash) && place['url']

          base = site.config['baseurl'].to_s
          options = labels(site, page).merge(arguments(context))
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

        def labels(site, page)
          data = site.data['pagination']
          return {} unless data.is_a?(Hash)

          lang = page['lang'] || site.config['lang']
          own = lang && data[lang.to_s].is_a?(Hash) ? data[lang.to_s]['list_nav'] : nil
          [data['list_nav'], own].select { |values| values.is_a?(Hash) }.reduce({}, :merge)
                                 .select { |key, value| LABELS.include?(key) && value.is_a?(String) }
        end

        def arguments(context)
          @arguments.transform_values { |value| context.evaluate(value) }.reject { |_, value| value.nil? }
        end
      end
    end

    Liquid::Template.register_tag('list_nav', ListNav::Tag)
  end
end
