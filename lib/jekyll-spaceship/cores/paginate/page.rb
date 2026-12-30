# frozen_string_literal: true

module Jekyll::Spaceship
  module Paginate
    # A page of a paginated page: a copy of the page (its front matter,
    # front matter defaults, layout and content) at a given URL.
    #
    # Its `name`, `path` and `url` are what jekyll-paginate-v2 gives its
    # pages, as plugins and themes may read them. The content is converted
    # like the page's own, so Markdown pages work too.
    class Page < Jekyll::Page
      # template: the page copied; name: the file name; url: its URL
      # relative_path: the path to give it instead of jekyll-paginate-v2's
      def initialize(template, name, url, relative_path: nil)
        @site = template.site
        @base = ''
        @own_relative_path = relative_path
        @url = url
        @name = name
        @template = template
        process(name)
        # convert like the page copied
        self.ext = template.ext
        # a deep copy that keeps the page's front matter defaults
        self.data = Jekyll::Utils.deep_merge_hashes(template.data, {})
        self.content = template.content
        validate_data! template.path
        validate_permalink! template.path
      end

      def relative_path
        @own_relative_path || super
      end

      # The source page's extension, for the processors (`path` may not
      # have it)
      def source_ext
        @template.ext
      end

      def source_page
        @template
      end
    end
  end
end
