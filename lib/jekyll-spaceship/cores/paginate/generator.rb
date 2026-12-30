# frozen_string_literal: true

module Jekyll::Spaceship
  module Paginate
    # Paginates the site's pages: a Jekyll generator, so the pages exist
    # before other plugins (sitemap, feed, SEO) and the render.
    #
    # Runs while `paginate-processor` is in the processors list, and only
    # for a site with jekyll-paginate's `paginate` config or pages with
    # jekyll-paginate-v2's `pagination: enabled: true` front matter. A page
    # whose `jekyll-spaceship` front matter turns the processor off is
    # left alone.
    class Generator < Jekyll::Generator
      safe true
      # before the generators of other plugins, which see the pages
      priority :high

      PROCESSOR = 'Jekyll::Spaceship::PaginateProcessor'

      def generate(site)
        processor = Manager.processors.find { |p| p.class.name == PROCESSOR }
        Run.new(site, processor).run unless processor.nil?
      end
    end

    # One pagination of a site.
    class Run
      OTHER_PLUGINS = {
        'jekyll-paginate' => -> { defined?(::Jekyll::Paginate::Pagination) },
        'jekyll-paginate-v2' => -> { defined?(::Jekyll::PaginateV2) }
      }.freeze

      def initialize(site, processor)
        @site = site
        @processor = processor
        @logger = Logger.new('PaginateProcessor')
        @generated = []
      end

      def run
        v1 = v1_per_page
        templates = v2_templates
        return if v1.nil? && templates.empty?
        return if step_aside?

        warn_unknown(Options.site(@site), '_config.yml')
        paginate_v1(v1) if v1
        templates.each { |template| paginate_v2(template) }
        check_collisions
      end

      private

      # --- jekyll-paginate: `paginate` and `paginate_path` ---------------

      def v1_per_page
        value = @site.config['paginate']
        return nil if value.nil? || value == false || value.to_s.strip.downcase == 'off'

        per_page = value.to_i
        return per_page if per_page.positive?

        @logger.warn "`paginate: #{value}` is not a positive number of posts per page; nothing is paginated"
        nil
      end

      def paginate_v1(per_page)
        template = v1_template
        if template.nil?
          @logger.warn 'paginate is set, but there is no index.html in the folders of ' \
                       "paginate_path (#{@site.config['paginate_path']}) to paginate; nothing is paginated"
          return
        end
        # its own `pagination:` front matter wins
        return if Options.enabled?(template) || !Manager.page_uses?(template, @processor)

        items = Sorter.sort(visible(@site.posts.docs), 'date', true)
        if items.empty?
          @logger.warn "#{template.path}: there are no posts to paginate"
          return
        end

        urls = Urls::V1.new(template, @site.config['paginate_path'])
        pages = Paginate.slices(items, per_page, 0)
        pages.each_with_index do |posts, index|
          num = index + 1
          page = num == 1 ? template : v1_page(template, urls.page_dir(num))
          page.pager = pager(:v1, urls, num, pages.size, posts, items.size, per_page)
          next if num == 1

          @site.pages << page
          @generated << page
        end
      end

      # The index.html deepest in the folders of paginate_path, as
      # jekyll-paginate chooses it
      def v1_template
        source = File.expand_path(@site.source)
        target = File.dirname(File.expand_path(@site.config['paginate_path'].to_s.sub(%r{\A/}, ''), source))
        folders = []
        until target == File.dirname(target) || target == File.dirname(source)
          folders << target
          target = File.dirname(target)
        end
        candidates = @site.pages.select do |page|
          page.name == 'index.html' &&
            folders.include?(File.dirname(File.expand_path(page.path.sub(%r{\A/}, ''), source)))
        end
        candidates.max_by { |page| page.path.size }
      end

      # A later page as jekyll-paginate makes it: the page read again into
      # another folder
      def v1_page(template, dir)
        page = Jekyll::Page.new(@site, @site.source, template.dir, template.name)
        page.dir = dir
        page
      end

      # --- jekyll-paginate-v2: `pagination:` ----------------------------

      def v2_templates
        return [] if Options.site_disabled?(@site)

        @site.pages.select { |page| Options.enabled?(page) }
      end

      def paginate_v2(template)
        page_config = Options.page(template)
        warn_unknown(page_config, template.path)
        return unless Manager.page_uses?(template, @processor)

        options = Options.merge(Options.site(@site), page_config)
        per_page = options['per_page'].to_i
        unless per_page.positive?
          @logger.warn "#{template.path}: per_page must be a positive number, not #{options['per_page'].inspect}"
          return
        end
        trail = trail_size(options['trail'], template.path)
        debug(template, options) if options['debug']

        all = items(template, options)
        offset = [options['offset'].to_i, 0].max
        items = all.drop(offset)
        @logger.warn "#{template.path}: there is nothing to paginate" if items.empty?

        slices = Paginate.slices(items, per_page, options['limit'].to_i)
        total = slices.size
        canonical = options['canonical_urls'] ? true : false
        urls = (canonical ? Urls::Canonical : Urls::V2).new(template, options, total)
        @site.pages.delete(template) unless canonical

        site_title = template.data['title'] || @site.config['title']
        pages = slices.each_with_index.map do |posts, index|
          num = index + 1
          page = canonical && num == 1 ? template : v2_page(template, urls, num, total, canonical)
          page.data['title'] = title(options['title'], site_title, num, total) if num > 1
          page.pager = pager(:v2, urls, num, total, posts, items.size, per_page)
          unless page.equal?(template)
            @site.pages << page
            @generated << page
          end
          page
        end
        trail(pages, trail, site_title)
      end

      def v2_page(template, urls, num, total, canonical)
        page =
          if canonical
            Page.new(template, template.name, urls.page_url(num), relative_path: template.relative_path)
          else
            Page.new(template, urls.file_name, urls.page_url(num))
          end
        page.data['pagination_info'] = { 'curr_page' => num, 'total_pages' => total }
        page.data['permalink'] = urls.page_path(num) if template.data['permalink']
        # as jekyll-paginate-v2 marks them, for themes that check it
        page.data['autogen'] = 'jekyll-paginate-v2' if num > 1
        page
      end

      def title(pattern, title, num, total)
        return title if pattern.nil?

        Urls.format(pattern.to_s.sub(':title', title.to_s), num, total)
      end

      # [before, after], or nil without a trail
      def trail_size(config, source)
        unless config.is_a?(Hash)
          @logger.warn "#{source}: trail must be a map of before and after, not #{config.inspect}" unless config.nil?
          return nil
        end
        size = [config['before'].to_i, config['after'].to_i].map { |n| [n, 0].max }
        size.all?(&:zero?) ? nil : size
      end

      def trail(pages, size, site_title)
        return if pages.size <= 1 || size.nil?

        before, after = size

        pages.each do |page|
          nums = Trail.window(page.pager.page, pages.size, before, after)
          page.pager.page_trail = nums.map do |num|
            other = pages[num - 1]
            title = num == 1 ? site_title : other.data['title']
            { 'num' => num, 'path' => other.pager['page_path'], 'title' => title }
          end
        end
      end

      # The items of a paginated page, filtered and sorted
      def items(template, options)
        docs = collections(options['collection'], template.path)
        docs = Filter.apply(docs, options)
        Sorter.sort(docs, options['sort_field'], options['sort_reverse'])
      end

      def collections(names, source)
        names = names.is_a?(String) ? names.split(/[;,\s]/) : Array(names)
        docs = names.map { |name| name.to_s.downcase.strip }.reject(&:empty?).uniq.flat_map do |name|
          if name == 'all'
            @site.collections.reject { |label, _| label == 'posts' }.values.flat_map(&:docs)
          elsif @site.collections.key?(name)
            @site.collections[name].docs
          else
            @logger.warn "#{source}: there is no collection #{name.inspect}"
            []
          end
        end
        visible(docs.reject { |doc| doc.data.key?('pagination') })
      end

      # Published (Jekyll's rules: `published`, `future`, drafts) and not
      # `hidden: true`
      def visible(docs)
        docs.select { |doc| !doc.data['hidden'] && @site.publisher.publish?(doc) }
      end

      # --- shared --------------------------------------------------------

      def pager(style, urls, num, total, posts, total_posts, per_page)
        link = ->(n) { n.nil? ? nil : urls.link(n) }
        previous = num > 1 ? num - 1 : nil
        following = num < total ? num + 1 : nil
        page_path = urls.respond_to?(:page_path) ? urls.page_path(num) : urls.link(num)
        Pager.new(style, {
          'page' => num, 'per_page' => per_page, 'posts' => posts,
          'total_posts' => total_posts, 'total_pages' => total,
          'previous_page' => previous, 'previous_page_path' => link.call(previous),
          'next_page' => following, 'next_page_path' => link.call(following),
          'page_path' => page_path,
          'first_page' => 1, 'first_page_path' => urls.link(1),
          'last_page' => total, 'last_page_path' => urls.link(total),
          'page_trail' => nil
        })
      end

      def step_aside?
        loaded = OTHER_PLUGINS.select { |_, check| check.call }.keys
        return false if loaded.empty?

        unless Run.warned?
          names = loaded.join(' and ')
          @logger.warn "#{names} is loaded, so jekyll-spaceship does not paginate. To switch, remove " \
                       "#{names} from your Gemfile and from `plugins:` in _config.yml; nothing else changes."
        end
        true
      end

      def self.warned?
        warned = @warned
        @warned = true
        warned
      end

      def warn_unknown(config, source)
        Options.unknown(config).each do |key|
          @logger.warn "#{source}: unknown pagination option `#{key}` is ignored"
        end
      end

      def debug(template, options)
        @logger.info "#{template.path}: #{options.reject { |k, _| k == 'debug' }.inspect}"
      end

      # Two pages writing the same file is an error, never an overwrite.
      def check_collisions
        return if @generated.empty?

        generated = @generated.to_h { |page| [page, true] }.compare_by_identity
        seen = {}
        writers.each do |item|
          path = item.destination(@site.dest)
          other = seen[path]
          seen[path] = item
          next if other.nil? || !(generated.key?(item) || generated.key?(other))

          raise PaginateError, "pagination: #{describe(item)} and #{describe(other)} " \
                               "would both be written to #{path.delete_prefix(@site.dest)}"
        end
      end

      def writers
        @site.pages + @site.docs_to_write + @site.static_files.select(&:write?)
      end

      def describe(item)
        if item.is_a?(Page)
          "page #{item.pager.page} of #{item.source_page.path}"
        elsif item.respond_to?(:pager) && item.pager.is_a?(Pager)
          "page #{item.pager.page} of #{item.path}"
        else
          item.respond_to?(:relative_path) ? item.relative_path.to_s : item.path.to_s
        end
      end
    end
  end
end
