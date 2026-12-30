# frozen_string_literal: true

module Jekyll::Spaceship
  module Paginate
    # Where each page of a paginated page goes, and the links to it.
    #
    # Every `paginator` path and trail path comes from #link, so they always
    # agree. Paths leave out the baseurl, like both plugins' paths: themes
    # add it with `relative_url` or `absolute_url`.
    #
    # The generated pages get the same URLs and files as with the plugin
    # whose config is used (V1, V2); Canonical is the opt-in
    # `canonical_urls` instead.
    module Urls
      PLACEHOLDER = /:(num|max|title|group\d*|name\d*)\b/

      # The pattern with every :num, :max (when total is given), :title
      # (when title is given) and, with a group (Groups::Group), :group and
      # :name (its slug and name) and :group1, :name1, ... (those of the
      # group at that level) filled in, in one pass: a title or a name that
      # has `:num` in it keeps it. A placeholder must end at a word
      # boundary, so `:names` or `:titles` is left as written.
      def self.format(pattern, num, total = nil, title: nil, group: nil)
        values = { 'num' => num, 'max' => total, 'title' => title }
        pattern.to_s.gsub(PLACEHOLDER) do |match|
          key = Regexp.last_match(1)
          value = values.key?(key) ? values[key] : group_value(group, key)
          value.nil? ? match : value.to_s
        end
      end

      def self.group_value(group, key)
        return nil if group.nil?

        kind, level = key.match(/\A(group|name)(\d*)\z/).captures
        target = level.empty? ? group : group.path[level.to_i - 1]
        return nil if target.nil? || level == '0'

        kind == 'group' ? target.slug : target.name
      end

      # The folder of a page's URL: /blog/ for /blog/, /blog/index.html
      # and /blog.html
      def self.base(url)
        url.end_with?('/') ? url : url.sub(%r{/index\.[^/.]*\z}, '/').sub(%r{\.[^/.]*\z}, '')
      end

      private_class_method :group_value

      def self.leading_slash(path)
        path.start_with?('/') ? path : "/#{path}"
      end

      def self.trailing_slash(path)
        path.end_with?('/') ? path : "#{path}/"
      end

      # jekyll-paginate: `paginate_path` is relative to the site root, the
      # first page is the page itself.
      class V1
        def initialize(template, paginate_path)
          @template = template
          @pattern = paginate_path.to_s
        end

        def link(num)
          return @template.url if num <= 1

          Urls.leading_slash(Urls.format(@pattern, num))
        end

        # The folder of a later page (its file is the page's name in it)
        def page_dir(num)
          link(num)
        end
      end

      # jekyll-paginate-v2: `permalink` is relative to the page's folder (or
      # its permalink); `indexpage` and `extension` name the files.
      class V2
        attr_reader :file_name

        def initialize(template, options, total = nil)
          @total = total
          base = template.data['permalink'] || template.dir
          @first = Urls.trailing_slash(base.to_s)
          @later = File.join(@first, options['permalink'].to_s)
          index = options['indexpage'].nil? ? '' : options['indexpage'].to_s.split('.').first.to_s
          @ext = options['extension'].nil? ? '' : dotted(options['extension'].to_s)
          @custom_index = !index.empty?
          @full_index = @custom_index ? index : 'index'
          @full_ext = @ext.empty? ? '.html' : @ext
          @file_name = index + @ext
          return unless @custom_index

          @first = full(@first, index, @ext)
          @later = full(@later, index, @ext)
        end

        # The link to page `num` (first/previous/next/last page paths).
        def link(num)
          Urls.format(num <= 1 ? @first : @later, num, @total)
        end

        # The URL the generated page gets, as jekyll-paginate-v2 gives it,
        # e.g. /blog/page2/index.html.
        def page_url(num)
          path = raw_page_path(num)
          return File.join(path, @file_name) if path.end_with?('/')
          return path if path.end_with?(@ext)

          path + @ext
        end

        # `page_path` and trail paths: jekyll-paginate-v2 ended them with
        # index.html; the same file's folder link agrees with the others.
        def page_path(num)
          path = raw_page_path(num)
          return path if @custom_index || !path.end_with?('/index.html')

          path.delete_suffix('index.html')
        end

        private

        def raw_page_path(num)
          Urls.format(full(num <= 1 ? @first : @later, @full_index, @full_ext), num, @total)
        end

        def full(url, index, ext)
          return url + index + ext if url.end_with?('/')
          return url + index unless url.include?('.')

          url
        end

        def dotted(ext)
          ext.start_with?('.') ? ext : ".#{ext}"
        end
      end

      # The new config's URLs: the first page is the page's own URL, later
      # pages nest under it (`page/:num` relative to the page, or an
      # absolute pattern), ending in the site's permalink style (pretty:
      # `/`, extensionless, or `.html`) unless the pattern gives its own.
      class Nested
        # the absolute pattern of later pages, e.g. /blog/page/:num/
        attr_reader :pattern

        def initialize(url, pattern, permalink, total = nil)
          @url = url
          @total = total
          base = Urls.base(url)
          later = pattern.start_with?('/') ? pattern : File.join(Urls.trailing_slash(base), pattern)
          @pattern = Nested.ending(later.squeeze('/'), permalink)
        end

        def link(num)
          num <= 1 ? @url : numbered(num)
        end

        # The URL of page `num` by the pattern, page 1 included
        def numbered(num)
          Urls.format(@pattern, num, @total)
        end

        def self.ending(path, permalink)
          return path if path.end_with?('/') || File.basename(path).include?('.')

          path + suffix(permalink.to_s)
        end

        # The ending Jekyll gives pages with this `permalink` setting
        def self.suffix(style)
          case style
          when 'pretty' then '/'
          when '', 'date', 'ordinal', 'weekdate', 'none' then '.html'
          else
            return '/' if style.end_with?('/')

            style.end_with?(':output_ext') || File.basename(style).include?('.') ? '.html' : ''
          end
        end
      end

      # Stable pages (Paginate.stable_split): page 1 is the page's own URL,
      # each later page has the number it keeps in its URL, counted from
      # the oldest page; `:max` is the highest number.
      class Stable
        # numbers: the number of each page in order (nil for the first)
        def initialize(url, pattern, permalink, numbers)
          @numbers = numbers
          @nested = Nested.new(url, pattern, permalink, numbers.compact.max || 1)
        end

        def pattern
          @nested.pattern
        end

        def link(num)
          number = @numbers[num - 1]
          number.nil? ? @nested.link(1) : @nested.numbered(number)
        end
      end

      # canonical_urls: the first page keeps the page's own URL; later
      # pages are nested under it, e.g. /blog.html -> /blog/page2/.
      class Canonical
        def initialize(template, options, total = nil)
          @total = total
          @url = template.url
          base = @url.end_with?('/') ? @url : @url.sub(%r{\.[^/.]*\z}, '')
          @later = File.join(Urls.trailing_slash(base), options['permalink'].to_s).squeeze('/')
        end

        def link(num)
          num <= 1 ? @url : Urls.format(@later, num, @total)
        end

        alias page_url link
        alias page_path link
      end
    end
  end
end
