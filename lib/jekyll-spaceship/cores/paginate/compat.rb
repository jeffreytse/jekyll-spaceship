# frozen_string_literal: true

module Jekyll::Spaceship
  module Paginate
    # What a translated jekyll-paginate or jekyll-paginate-v2 config
    # (Legacy) does that the new config doesn't, given to the engine with
    # its Settings (`compat:`); never set from front matter. The engine
    # asks it for:
    #
    # - `style`: the `paginator` fields, the plugin's only, in its order
    #   (Paginator);
    # - `links(first, total)`: the plugin's link builder (Urls::V1, V2,
    #   Canonical), for every URL and path;
    # - `page(first, urls, num, total, group)`: the page the plugin makes
    #   for page `num` (the first page may replace the page paginated);
    # - `finish(pages)`: what needs every page (the trail);
    # - `skip?(item)`: the items the plugin leaves out;
    # - `order`: the plugin's sort (Sorter).
    module Compat
      # Sorter: the whole order reversed with `reverse`, equal values too,
      # missing values first (last when reversed), as both plugins sort
      SortOrder = Struct.new(:field, :reverse) do
        def sort(items)
          Sorter.sort(items, field, reverse)
        end
      end

      # jekyll-paginate: the posts, newest first; later pages are the page
      # read again into the folders of `paginate_path`
      class V1
        attr_reader :order

        def initialize(paginate_path)
          @paginate_path = paginate_path
          @order = SortOrder.new('date', true)
        end

        def style
          :v1
        end

        def skip?(_item)
          false
        end

        def links(first, _total)
          Urls::V1.new(first, @paginate_path)
        end

        def page(first, urls, num, _total, _group)
          return first if num == 1

          page = Jekyll::Page.new(first.site, first.site.source, first.dir, first.name)
          page.dir = urls.page_dir(num)
          page
        end

        def finish(_pages); end
      end

      # jekyll-paginate-v2: its URLs and file names (or `canonical_urls`),
      # titles, `pagination_info`, `autogen` and trail; items with any
      # `pagination:` front matter are left out. autopage: the kind of
      # autopage (tag, category, collection) of a translated `autopages:`.
      class V2
        attr_reader :order

        def initialize(site, options, trail, autopage: nil)
          @site = site
          @options = options
          @trail = trail
          @autopage = autopage
          @canonical = options['canonical_urls'] ? true : false
          @order = SortOrder.new(options['sort_field'], options['sort_reverse'])
        end

        def style
          :v2
        end

        def skip?(item)
          item.data.key?('pagination')
        end

        def links(first, total)
          (@canonical ? Urls::Canonical : Urls::V2).new(first, @options, total)
        end

        def page(first, urls, num, total, group)
          return first if @canonical && num == 1

          page = if @canonical
                   Page.new(first, first.name, urls.page_url(num), relative_path: first.relative_path)
                 else
                   Page.new(first, urls.file_name, urls.page_url(num))
                 end
          page.data['title'] = title(first, num, total) if num > 1
          page.data['pagination_info'] = { 'curr_page' => num, 'total_pages' => total }
          page.data['permalink'] = urls.page_path(num) if first.data['permalink']
          # as jekyll-paginate-v2 marks them, for themes that check it
          page.data['autogen'] = 'jekyll-paginate-v2' if num > 1
          autopage(page, group) if @autopage && group
          page
        end

        def finish(pages)
          return if pages.size <= 1 || @trail.nil?

          before, after = @trail
          titled = first_title(pages.first)
          pages.each do |page|
            nums = Trail.window(page.pager.page, pages.size, before, after)
            page.pager.page_trail = nums.map do |num|
              other = pages[num - 1]
              { 'num' => num, 'path' => other.pager['page_path'], 'title' => num == 1 ? titled : other.data['title'] }
            end
          end
        end

        private

        # The title of the first page, or the site's
        def first_title(first)
          first.data['title'] || @site.config['title']
        end

        def title(first, num, total)
          pattern = @options['title']
          return first_title(first) if pattern.nil?

          Urls.format(pattern, num, total, title: first_title(first).to_s)
        end

        # The data jekyll-paginate-v2 gives an autopage: its layout and
        # display name, and its own value (the lower-cased name) in
        # `pagination:`
        def autopage(page, group)
          info = { 'layout_path' => page.data['autopage']['layout_path'], 'display_name' => group.name }
          page.data['autopage'] = info
          page.data['autopages'] = info.dup
          page.data['pagination'] = page.data['pagination'].merge(@autopage => group.name.downcase)
        end
      end
    end
  end
end
