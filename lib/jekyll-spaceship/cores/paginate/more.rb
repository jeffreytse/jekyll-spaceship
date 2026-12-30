# frozen_string_literal: true

module Jekyll::Spaceship
  module Paginate
    # The script of {% pagination style: more %} and `style: infinite`
    # (more.js), which PaginateProcessor adds once, at the end of the body,
    # to pages that use them. It is inline: no file to write, keep or find
    # under the baseurl, and nothing on pages that don't use it. It is the
    # same text on every page, so a Content-Security-Policy can allow it by
    # its hash.
    #
    # It turns the page links of the navigation into a "Load more" button.
    # The next page is fetched as HTML (same origin only) and the children
    # of its `[data-paginate-items]` element are appended to this page's,
    # so a theme keeps its own item markup; its page links replace these.
    module More
      MARK = 'data-paginate-style'
      SCRIPT_MARK = 'pagination-more'
      SCRIPT = File.read(File.join(__dir__, 'more.js')).freeze
    end
  end
end
