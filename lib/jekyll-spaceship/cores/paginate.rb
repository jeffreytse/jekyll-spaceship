# frozen_string_literal: true

module Jekyll::Spaceship
  # Raised when pagination can't build the site, e.g. two pages would be
  # written to the same file.
  class PaginateError < StandardError; end

  # Pagination: lists of posts or collection items across pages, with the
  # config of jekyll-paginate and jekyll-paginate-v2. Item selection,
  # sorting, URLs and the generated pages are separate parts, for other
  # page generators to use.
  module Paginate
    # The pager of the page at a URL, for {% pagination %}
    def self.pager_at(site, url)
      unless @index_site.equal?(site)
        @index_site = site
        @index = site.pages.each_with_object({}) { |page, index| index[page.url] = page.pager if page.pager }
      end
      @index[url]
    end

    def self.reset_index
      @index_site = nil
      @index = nil
    end

    # Items cut into pages of per_page; at most `limit` pages (0: all).
    # An empty list still makes one (empty) page.
    def self.slices(items, per_page, limit)
      split(items, [per_page], limit)
    end

    # Items cut into pages: the first page has sizes[0] items, the second
    # sizes[1], and so on, the last size repeating; at most `limit` pages
    # (0: all). An empty list still makes one (empty) page.
    def self.split(items, sizes, limit = 0)
      pages = []
      start = 0
      while start < items.size && !(limit.positive? && pages.size >= limit)
        size = sizes[pages.size] || sizes.last
        pages << items[start, size]
        start += size
      end
      pages.empty? ? [[]] : pages
    end
  end
end

require_relative 'paginate/fields'
require_relative 'paginate/sorter'
require_relative 'paginate/where'
require_relative 'paginate/order'
require_relative 'paginate/groups'
require_relative 'paginate/formats'
require_relative 'paginate/settings'
require_relative 'paginate/neighbours'
require_relative 'paginate/navigation'
require_relative 'paginate/filter'
require_relative 'paginate/pager'
require_relative 'paginate/paginator'
require_relative 'paginate/urls'
require_relative 'paginate/options'
require_relative 'paginate/page'
require_relative 'paginate/layouts'
require_relative 'paginate/config_page'
require_relative 'paginate/engine'
require_relative 'paginate/themes'
require_relative 'paginate/tag'
require_relative 'paginate/list_nav'
require_relative 'paginate/generator'
