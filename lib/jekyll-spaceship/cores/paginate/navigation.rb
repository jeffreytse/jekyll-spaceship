# frozen_string_literal: true

require 'cgi'

module Jekyll::Spaceship
  module Paginate
    # The page navigation of `{% pagination %}`: Previous, the pages
    # around the current one with the first and last, gaps, and Next.
    module Navigation
      DEFAULTS = {
        # pages shown on each side of the current one
        'window' => 2,
        # always show the first and the last page
        'ends' => true,
        # Previous / Next that lead nowhere: a disabled `span`, or `hide`
        'disabled' => 'span',
        # class of the nav; its parts add -item, -link, -current, ...
        'class' => 'pagination',
        'previous' => 'Previous',
        'next' => 'Next',
        'label' => 'Pagination',
        'gap' => '…',
        # `pages`; `more`: a "Load more" button that appends the next
        # page's items in place (Paginate::More); `infinite`: the same,
        # loading as the button scrolls into view, at most `loads` times
        'style' => 'pages',
        'loads' => 3,
        # the button, while it loads, and the status after (:count items
        # loaded, :shown so far, of :total)
        'more' => 'Load more',
        'loading' => 'Loading…',
        'loaded' => 'Loaded :count more, :shown of :total'
      }.freeze

      LABELS = %w[previous next label gap more loading loaded].freeze

      STYLES = %w[pages more infinite].freeze

      # Page numbers to show, with :gap for pages left out; a gap of one
      # page shows that page instead.
      def self.numbers(page, total, window, ends)
        shown = ((page - window)..(page + window)).select { |n| n.between?(1, total) }
        shown = (shown | [1, total]).sort if ends
        result = []
        last = 0
        shown.each do |num|
          hole(result, last, num)
          result << num
          last = num
        end
        hole(result, last, total + 1)
        result
      end

      def self.hole(result, from, to)
        size = to - from - 1
        result << (size == 1 ? from + 1 : :gap) if size.positive?
      end

      # link: the URL of a page (with the baseurl), options: DEFAULTS'
      # keys; empty for a single page. counts: { shown:, total: }, the
      # items through this page and in all, for the `more` styles.
      def self.render(page, total, link, options, counts = nil)
        return '' if total.to_i <= 1

        o = DEFAULTS.merge(options)
        p = h(o['class'])
        window = [o['window'].to_i, 0].max
        items = []
        items << step(p, 'previous', page > 1 ? link.call(page - 1) : nil, 'prev', o)
        numbers(page, total, window, o['ends'] != false).each do |num|
          items << if num == :gap
                     %(<li class="#{p}-item #{p}-gap"><span aria-hidden="true">#{h(o['gap'])}</span></li>)
                   elsif num == page
                     %(<li class="#{p}-item"><a class="#{p}-link #{p}-current" href="#{h(link.call(num))}" aria-current="page">#{num}</a></li>)
                   else
                     %(<li class="#{p}-item"><a class="#{p}-link" href="#{h(link.call(num))}">#{num}</a></li>)
                   end
        end
        items << step(p, 'next', page < total ? link.call(page + 1) : nil, 'next', o)
        %(<nav class="#{p}" aria-label="#{h(o['label'])}" data-spaceship="pagination"#{more(o, counts)}><ul class="#{p}-list">) +
          items.compact.join + '</ul></nav>'
      end

      def self.step(p, name, url, rel, options)
        label = h(options[name])
        if url
          %(<li class="#{p}-item #{p}-#{name}"><a class="#{p}-link" href="#{h(url)}" rel="#{rel}">#{label}</a></li>)
        elsif options['disabled'].to_s != 'hide'
          %(<li class="#{p}-item #{p}-#{name}"><span class="#{p}-link #{p}-disabled">#{label}</span></li>)
        end
      end

      # What the script of the `more` styles reads (Paginate::More)
      def self.more(options, counts)
        style = options['style'].to_s
        return '' unless %w[more infinite].include?(style) && counts

        data = { 'style' => style, 'more' => options['more'], 'loading' => options['loading'],
                 'loaded' => options['loaded'], 'shown' => counts[:shown], 'total' => counts[:total] }
        data['loads'] = [options['loads'].to_i, 0].max if style == 'infinite'
        data.map { |name, value| %( data-paginate-#{name}="#{h(value)}") }.join
      end

      def self.h(value)
        CGI.escapeHTML(value.to_s)
      end

      private_class_method :hole, :step, :more, :h
    end
  end
end
