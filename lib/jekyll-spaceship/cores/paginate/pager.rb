# frozen_string_literal: true

module Jekyll::Spaceship
  module Paginate
    # The `paginator` Liquid object of a page.
    #
    # The fields, and their order, are those of the plugin whose config is
    # used, so a theme sees the same. With jekyll-paginate's config there is
    # no first_page_path and the like: themes such as Minimal Mistakes test
    # for them to tell the two plugins apart.
    class Pager
      V1_FIELDS = %w[
        page per_page posts total_posts total_pages
        previous_page previous_page_path next_page next_page_path
      ].freeze

      V2_FIELDS = %w[
        per_page posts total_posts total_pages page page_path
        previous_page previous_page_path next_page next_page_path
        first_page first_page_path last_page last_page_path page_trail
      ].freeze

      attr_reader :fields
      # what gives the link to any page (Urls), for {% pagination %}
      attr_accessor :links

      # style: :v1 or :v2, the plugin whose field order to use
      def initialize(style, fields)
        @style = style
        @fields = fields
      end

      def [](name)
        @fields[name.to_s]
      end

      def page
        @fields['page']
      end

      def posts
        @fields['posts']
      end

      def total_pages
        @fields['total_pages']
      end

      def link(num)
        @links&.link(num)
      end

      def page_trail=(trail)
        @fields['page_trail'] = trail
      end

      def to_liquid
        order = @style == :v1 ? V1_FIELDS : V2_FIELDS
        order.to_h { |name| [name, @fields[name]] }
      end
    end

    # The pages of a trail: up to `before` pages before the current one and
    # `after` pages after it, shifted at the first and last page so the
    # trail keeps its length.
    module Trail
      def self.window(page, total, before, after)
        before = [before.to_i, 0].max
        after = [after.to_i, 0].max
        length = before + after + 1
        first = [page - before, 1].max
        last = [first + length - 1, total].min
        first = [last - length + 1, 1].max
        (first..last)
      end
    end
  end
end
