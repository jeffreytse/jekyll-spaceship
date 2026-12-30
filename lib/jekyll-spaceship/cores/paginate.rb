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
    # Items cut into pages of per_page; at most `limit` pages (0: all).
    # An empty list still makes one (empty) page.
    def self.slices(items, per_page, limit)
      slices = items.each_slice(per_page).to_a
      slices = slices.first(limit) if limit.positive?
      slices.empty? ? [[]] : slices
    end
  end
end

require_relative 'paginate/sorter'
require_relative 'paginate/filter'
require_relative 'paginate/pager'
require_relative 'paginate/urls'
require_relative 'paginate/options'
require_relative 'paginate/page'
require_relative 'paginate/generator'
