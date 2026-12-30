# frozen_string_literal: true

module Jekyll::Spaceship
  module Paginate
    # The `paginator` Liquid object of the new config.
    #
    # Its own fields have clear names; every link is `{ num, url }` (or
    # nil), and every URL leaves out the baseurl, like `page.url`: pipe it
    # through `relative_url`. The names of jekyll-paginate and
    # jekyll-paginate-v2 are there too, with the same values, so existing
    # theme templates work.
    #
    # The style says which fields Liquid sees: all of them here; a
    # translated legacy config would show only its plugin's fields.
    class Paginator < Pager
      FIELDS = %w[
        items page per_page total_items total_pages url first previous next last pages
        posts total_posts page_path previous_page previous_page_path next_page next_page_path
        first_page first_page_path last_page last_page_path page_trail
      ].freeze

      # page: this page's number; per_page: the page sizes (the last one
      # repeats); links: the URL of any page (Urls); titles: the title of
      # any page
      def initialize(page:, total_pages:, items:, per_page:, total_items:, links:, titles:)
        super(:spaceship, {
          'page' => page, 'posts' => items, 'total_pages' => total_pages,
          'per_page' => per_page[page - 1] || per_page.last, 'total_posts' => total_items
        })
        self.links = links
        @titles = titles
      end

      # The trails are made when a page is rendered, not kept for every page
      def to_liquid
        num = page
        total = total_pages
        previous = num > 1 ? num - 1 : nil
        following = num < total ? num + 1 : nil
        values = {
          'items' => posts, 'page' => num, 'per_page' => @fields['per_page'],
          'total_items' => @fields['total_posts'], 'total_pages' => total, 'url' => link(num),
          'first' => entry(1), 'previous' => entry(previous), 'next' => entry(following), 'last' => entry(total),
          'pages' => (1..total).map { |n| { 'num' => n, 'url' => link(n), 'current' => n == num } }
        }
        values.merge(aliases(values, previous, following)).slice(*FIELDS)
      end

      private

      def entry(num)
        num.nil? ? nil : { 'num' => num, 'url' => link(num) }
      end

      def aliases(values, previous, following)
        {
          'posts' => values['items'], 'total_posts' => values['total_items'], 'page_path' => values['url'],
          'previous_page' => previous, 'previous_page_path' => values['previous']&.fetch('url'),
          'next_page' => following, 'next_page_path' => values['next']&.fetch('url'),
          'first_page' => 1, 'first_page_path' => values['first']['url'],
          'last_page' => values['total_pages'], 'last_page_path' => values['last']['url'],
          'page_trail' => values['pages'].map { |p| { 'num' => p['num'], 'path' => p['url'], 'title' => @titles.call(p['num']) } }
        }
      end
    end
  end
end
