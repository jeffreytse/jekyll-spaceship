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
    # The data attributes of pagination's HTML (README: "Data attributes").
    # Markup that themes may select, style or script has data-paginate-*;
    # the <style> and <script> PaginateProcessor adds have
    # data-spaceship="pagination", as other processors mark theirs.
    module Marks
      NAV = 'data-paginate-nav'           # {% pagination %}
      LIST = 'data-paginate-list'         # the built-in list (Layouts)
      LIST_NAV = 'data-paginate-list-nav' # {% list_nav %}
      ITEMS = 'data-paginate-items'       # the items "Load more" adds to
      STYLE = 'data-paginate-style'       # a nav with a `more` style
      ASSET = 'data-spaceship="pagination"'
    end

    PROCESSOR = 'Jekyll::Spaceship::PaginateProcessor'

    # The paginate-processor in the processors list, or nil
    def self.processor
      Manager.processors.find { |p| p.class.name == PROCESSOR }
    end

    # The logger pagination warns through, named after the processor
    def self.logger
      @logger ||= Logger.new('PaginateProcessor')
    end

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

    # Items (newest first) cut into stable pages: [items, number] per page
    # in list order. Numbered pages hold sizes.last items each, counted
    # from the oldest item: page n holds the n-th oldest of them, and keeps
    # it as newer items arrive. The first page (number nil, the page itself)
    # holds the newest items that don't fill a numbered page, joined by the
    # fewest newest full pages needed to show at least sizes.first items
    # with a list of sizes (at least one item otherwise). A full page gets
    # its number once it is no longer shown whole on the first page, so a
    # number never moves. At most `limit` pages (0: all), the oldest left
    # out. An empty list still makes one (empty) page.
    def self.stable_split(items, sizes, limit = 0)
      size = sizes.last
      least = sizes.size > 1 ? sizes.first : 1
      full, rest = items.size.divmod(size)
      joined = rest >= least ? 0 : [(least - rest + size - 1) / size, full].min
      shown = rest + (joined * size)
      numbered = (full - joined).downto(1).map { |num| [items[items.size - (num * size), size], num] }
      numbered = numbered.first(limit - 1) if limit.positive?
      [[items.first(shown), nil]] + numbered
    end
  end
end

require_relative 'paginate/fields'
require_relative 'paginate/sorter'
require_relative 'paginate/where'
require_relative 'paginate/order'
require_relative 'paginate/groups'
require_relative 'paginate/settings'
require_relative 'paginate/lists'
require_relative 'paginate/tag_helpers'
require_relative 'paginate/navigation'
require_relative 'paginate/more'
require_relative 'paginate/styles'
require_relative 'paginate/seo'
require_relative 'paginate/pager'
require_relative 'paginate/paginator'
require_relative 'paginate/urls'
require_relative 'paginate/options'
require_relative 'paginate/page'
require_relative 'paginate/layouts'
require_relative 'paginate/config_page'
require_relative 'paginate/engine'
require_relative 'paginate/compat'
require_relative 'paginate/autopages'
require_relative 'paginate/legacy'
require_relative 'paginate/themes'
require_relative 'paginate/tag'
require_relative 'paginate/list_nav'
require_relative 'paginate/generator'
