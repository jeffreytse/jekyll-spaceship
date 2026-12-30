# frozen_string_literal: true

require 'digest'

module Jekyll::Spaceship
  # Pagination (see cores/paginate.rb). The pages are made by
  # Paginate::Generator while this processor is in the processors list;
  # it does nothing unless the site has pagination config.
  class PaginateProcessor < Processor
    priority :lowest

    # nothing to do in pages' content
    def process?
      false
    end

    # Pages of one paginated page can have the same text: keep their
    # cached results apart, and out of date once their items change.
    def cache_dependency(page, _event)
      pager = page.respond_to?(:pager) ? page.pager : nil
      return unless pager.is_a?(Paginate::Pager)

      items = Array(pager.posts).map { |item| item.respond_to?(:url) ? item.url : item.to_s }
      "paginate:#{page.url}:#{pager.page}:#{Digest::SHA256.hexdigest(items.join("\0"))}"
    end
  end
end
