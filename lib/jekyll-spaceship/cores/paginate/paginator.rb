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
    # The style says which fields Liquid sees: all of them (:spaceship), or
    # with a translated jekyll-paginate or jekyll-paginate-v2 config (:v1,
    # :v2) exactly that plugin's fields, in its order (Pager::V1_FIELDS,
    # Pager::V2_FIELDS), as themes check for fields to tell them apart.
    class Paginator < Pager
      # the page's group (Groups::Group), on group pages
      attr_reader :group

      FIELDS = %w[
        items page per_page total_items total_pages url first previous next last pages
        posts total_posts page_path previous_page previous_page_path next_page next_page_path
        first_page first_page_path last_page last_page_path page_trail group groups
      ].freeze

      # page: this page's number; per_page: the item count of each page
      # (the last one repeats), which `per_page` and #items_through read;
      # links: the URL of any page (Urls); group: the page's
      # group (Groups::Group), on group pages; style: :spaceship, :v1 or :v2
      def initialize(page:, total_pages:, items:, per_page:, total_items:, links:, group: nil, style: :spaceship)
        super(style, {
          'page' => page, 'posts' => items, 'total_pages' => total_pages,
          'per_page' => per_page[page - 1] || per_page.last, 'total_posts' => total_items
        })
        self.links = links
        @group = group
        @sizes = per_page
        @fields.merge!(plugin_fields) unless style == :spaceship
      end

      # The items on this page and those before it
      def items_through
        shown = (1..page).sum { |num| @sizes[num - 1] || @sizes.last }
        [shown, @fields['total_posts'].to_i].min
      end

      # What the page shows, for the build cache: its items (group
      # entries with their counts) and its group navigation
      def cache_parts
        items = Array(posts).map do |item|
          next item.values.join("\u0001") if item.is_a?(Hash)

          item.respond_to?(:url) ? item.url : item.to_s
        end
        items + [@group.nil? ? '' : @group.path.map { |g| g.navigation.to_s }.join("\u0001")]
      end

      # Made when a page is rendered, not kept for every page; `pages` makes
      # only the entries a template reads
      def to_liquid
        return super unless @style == :spaceship

        num = page
        total = total_pages
        previous = num > 1 ? num - 1 : nil
        following = num < total ? num + 1 : nil
        values = {
          'items' => posts, 'page' => num, 'per_page' => @fields['per_page'],
          'total_items' => @fields['total_posts'], 'total_pages' => total, 'url' => link(num),
          'first' => entry(1), 'previous' => entry(previous), 'next' => entry(following), 'last' => entry(total),
          'pages' => Pages.new(self),
          'group' => @group&.navigation, 'groups' => @group.nil? ? [] : @group.path.map(&:navigation)
        }
        values.merge(aliases(values, previous, following)).slice(*FIELDS)
      end

      private

      # The paths of the plugin's fields, from its link builder (Urls::V1,
      # V2, Canonical); page_trail is set once every page is made
      def plugin_fields
        num = page
        total = total_pages
        previous = num > 1 ? num - 1 : nil
        following = num < total ? num + 1 : nil
        {
          'previous_page' => previous, 'previous_page_path' => previous && link(previous),
          'next_page' => following, 'next_page_path' => following && link(following),
          'page_path' => links.respond_to?(:page_path) ? links.page_path(num) : link(num),
          'first_page' => 1, 'first_page_path' => link(1), 'last_page' => total, 'last_page_path' => link(total),
          'page_trail' => nil
        }
      end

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
          # as jekyll-paginate-v2 without `trail:`; paginator.pages lists every page
          'page_trail' => nil
        }
      end
    end

    # `paginator.pages`: every page as `{ num, url, current }`, each made
    # when read, so a template showing a few pages of many (a `for` with
    # `offset` and `limit`) costs only those.
    class Pages
      include Enumerable

      def initialize(paginator)
        @paginator = paginator
      end

      def to_liquid
        self
      end

      def size
        @paginator.total_pages
      end
      alias length size

      def each
        return to_enum(:each) unless block_given?

        (1..size).each { |num| yield entry(num) }
      end

      # Liquid's `for` with offset and limit
      def load_slice(from, to = nil)
        to = to.nil? ? size : [to, size].min
        (from + 1..to).map { |num| entry(num) }
      end

      # paginator.pages[0]
      def [](index)
        return nil unless index.is_a?(Integer)

        index += size if index.negative?
        index.between?(0, size - 1) ? entry(index + 1) : nil
      end
      alias fetch []

      def first(count = nil)
        return load_slice(0, count) unless count.nil?

        size.positive? ? entry(1) : nil
      end

      def last(count = nil)
        return load_slice([size - count, 0].max) unless count.nil?

        size.positive? ? entry(size) : nil
      end

      private

      def entry(num)
        { 'num' => num, 'url' => @paginator.link(num), 'current' => num == @paginator.page }
      end
    end
  end
end
