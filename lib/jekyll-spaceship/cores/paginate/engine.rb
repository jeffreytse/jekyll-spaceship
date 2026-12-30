# frozen_string_literal: true

module Jekyll::Spaceship
  module Paginate
    # Paginates the pages whose front matter has `paginate:` (Settings),
    # and those of a translated jekyll-paginate or jekyll-paginate-v2
    # config (Legacy), whose Settings have a Compat.
    #
    # A page's items go through one pipeline: collect, filter (Where),
    # sort (Order), skip `offset`, split into groups (Groups), then each
    # listing is split into pages of `per_page` (Paginate.split), and each
    # page gets its URL (Urls::Nested), its `paginator` (Paginator)
    # and `page.paginated`. Page 1 is the page itself; later pages are
    # copies of it (Page).
    #
    # A grouped page makes several listings: its own (every item, or its
    # groups with `overview: true`; none with `index: false`, which leaves
    # the page out of the site) and one per group, each on a copy of the
    # page at the group's URL. Pages defined in config (ConfigPage)
    # and their group pages use a built-in list when they have no layout
    # (Layouts).
    class Engine
      MODE = 'paginate'
      # where the site defaults are, for warnings
      DEFAULTS_SOURCE = '_config.yml (jekyll-spaceship: paginate-processor: defaults)'

      # pages with a valid `paginate:` config, and the pages made for them
      attr_reader :claimed, :generated

      def initialize(site, processor)
        @site = site
        @processor = processor
        @logger = Logger.new('PaginateProcessor')
        @claimed = []
        @generated = []
      end

      def run
        defaults = site_defaults
        # In URL order, not site.pages order, which follows the order the
        # file system lists folders in: where the first page wins (a list
        # name), every machine gives the same result.
        templates = @site.pages.select { |page| Settings.page?(page) && Manager.page_uses?(page, @processor) }
                         .sort_by { |page| [page.url.to_s, page.path.to_s] }
        Layouts.register(@site)
        templates.each do |template|
          settings = Settings.new(template.data['paginate'], defaults)
          settings.errors.each { |error| @logger.warn "#{source(template)}: #{error}" }
          next unless settings.valid?

          warn_conflict(template)
          paginate(template, settings)
        end
        self
      end

      # Paginates a page with its settings
      def paginate(template, settings)
        @claimed << template
        skip = settings.compat ? settings.compat.method(:skip?) : Items.method(:template?)
        found = Items.collect(@site, settings.collections, source(template), @logger, skip: skip)
                     .select { |item| settings.where.match?(item) }
        items = settings.order.sort(found).drop(settings.offset)
        @logger.warn "#{source(template)}: there is nothing to paginate" if items.empty?
        if settings.levels.empty?
          @logger.warn "#{source(template)}: overview needs group; it is ignored" if settings.overview
          @logger.warn "#{source(template)}: index: false needs group; it is ignored" unless settings.index
        end
        title = (template.data['title'] || @site.config['title']).to_s
        asked = template.data['layout']
        intro = template.content
        groups = group(template, settings, items, found)
        if settings.index || settings.levels.empty?
          own_listing(template, settings, items, groups, title, asked)
        else
          remove(template)
        end
        group_pages(template, settings, groups, title, asked, intro)
      end

      private

      # The defaults of every page, checked once per build
      def site_defaults
        defaults = @processor.config['defaults']
        return {} if defaults.nil?

        Settings.check(defaults).each { |error| @logger.warn "#{DEFAULTS_SOURCE}: #{error}" }
        defaults.is_a?(Hash) ? defaults : {}
      end

      # The page's own listing: its items, or its groups with `overview`
      def own_listing(template, settings, items, groups, title, asked)
        overview = settings.overview && !groups.empty?
        Layouts.apply(template, asked, overview, @site) if template.is_a?(ConfigPage)
        list = overview ? nil : list_of(template, settings, nil, title)
        listing(template, settings, overview ? entries(groups) : items, title, nil,
                list: list, stable: settings.stable && !overview)
      end

      # The groups of the items, with their URLs; collisions are warned of
      def group(template, settings, items, found)
        return [] if settings.levels.empty?

        kept = items.to_h { |item| [item, true] }.compare_by_identity
        warnings = []
        groups = Groups.split(items, settings.levels, found_in: found.select { |item| kept.key?(item) }, warnings: warnings)
        warnings.each { |warning| @logger.warn "#{source(template)}: group: #{warning}" }
        place(template, settings, groups)
        groups
      end

      def place(template, settings, groups)
        groups.each do |group|
          group.url = group_url(template, settings.levels[group.level - 1], group)
          place(template, settings, group.children)
        end
      end

      # A group's URL: its level's permalink (with :group, :group1, ...)
      # relative to the parent page, or absolute. By default the first
      # level is in a folder named after the field (/tags/ruby/), unless
      # the page's URL ends with it; date groups are under the page by
      # their date (/2024/05/); others under their parent (/books/fiction/).
      def group_url(template, level, group)
        pattern = level.permalink || default_permalink(template, level, group)
        anchor = group.parent.nil? || (level.permalink.nil? && level.date?) ? template.url : group.parent.url
        path = Groups.format(pattern, group)
        unless path.start_with?('/')
          path = File.join(Urls.trailing_slash(Urls.base(Jekyll::URL.unescape_path(anchor))), path)
        end
        Jekyll::URL.escape_path(Urls::Nested.ending(path.squeeze('/'), @site.config['permalink']))
      end

      def default_permalink(template, level, group)
        return ':group/' if group.level > 1 || level.date? || level.by == 'letter'

        folder = Jekyll::Utils.slugify(level.field)
        base = Urls.base(Jekyll::URL.unescape_path(template.url))
        base.chomp('/').end_with?("/#{folder}") ? ':group/' : "#{folder}/:group/"
      end

      # Overview items: { name, slug, url, count }
      def entries(groups)
        groups.map { |group| group.entry.slice('name', 'slug', 'url', 'count') }
      end

      def group_pages(template, settings, groups, parent_title, asked, intro)
        groups.each do |group|
          level = settings.levels[group.level - 1]
          title = Groups.format(level.title || (parent_title.empty? ? ':name' : ':name - :title'), group, parent_title)
          page = group_page(template, group, title)
          page.content = intro
          layout = level.layout || asked
          page.data['layout'] = layout
          children = settings.overview && group.level < settings.levels.size && !group.children.empty?
          Layouts.apply(page, layout, children, @site) if layout || template.is_a?(ConfigPage)
          list = children ? nil : list_of(template, settings, group, group.name)
          stable = !children && (level.stable.nil? ? settings.stable : level.stable)
          listing(page, settings, children ? entries(group.children) : group.items, title, group,
                  list: list, stable: stable)
          group_pages(template, settings, group.children, title, asked, intro)
        end
      end

      # The first page of a group, named after the page and the group,
      # e.g. blog/index-tags-ruby.md
      def group_page(template, group, title)
        copy_at(template, group.path.map { |g| g.slug.tr('/', '-') }.join('-'), group.url, title)
      end

      # A listing (items, or groups) paginated from its first page; list:
      # [name, title, source] of a list whose items get their places (Lists);
      # stable: numbered pages keep their items (Paginate.stable_split)
      def listing(first, settings, listing, title, group, list: nil, stable: false)
        pages = slices(settings, listing, stable)
        Lists.add(list[0], list[1], first.url, pages.flat_map(&:first), list[2]) if list
        total = pages.size
        urls, max, sizes = links(first, settings, pages, stable)
        made = pages.each_with_index.map do |(slice, number), index|
          num = index + 1
          page = if settings.compat
                   translated(first, settings.compat.page(first, urls, num, total, group), num)
                 else
                   own_page(first, urls, num, total, number, max, settings.title, title, stable)
                 end
          page.pager = Paginator.new(page: num, total_pages: total, items: slice, per_page: sizes,
                                     total_items: listing.size, links: urls, group: group, style: settings.style)
          page
        end
        settings.compat&.finish(made)
      end

      # Page `num` of a listing; number: the number in its URL and title
      def own_page(first, urls, num, total, number, max, pattern, title, stable)
        page = num == 1 ? first : copy(first, urls.link(num), number, Urls.format(pattern, number, max, title: title))
        page.data['paginated'] = { 'source' => first.url, 'page' => num, 'total_pages' => total, 'mode' => MODE }
        # the numbers of its URL and title, which differ when stable
        page.data['paginated'].merge!('number' => number, 'max' => max) if stable
        page
      end

      # A page of a translated config (Compat#page); a first page that
      # isn't the listing's own replaces it
      def translated(first, page, num)
        return page if page.equal?(first)

        remove(first) if num == 1
        add(page)
      end

      # [name, title, source] of a list of items with `lists:`, or nil. The
      # name is the one given, else the page's slug; a group's is its slugs
      # from the first level (ruby, books/fiction), after the name given.
      def list_of(template, settings, group, title)
        given = settings.lists
        return nil unless given

        given = nil unless given.is_a?(String)
        return [given || page_slug(template), title, source(template)] if group.nil?

        path = group.path.map(&:slug).join('/')
        [given ? "#{given}/#{path}" : path, title, source(template)]
      end

      # The last part of the page's URL: guide for /guide/ and
      # /guides/index.html; index for the site's root
      def page_slug(template)
        slug = File.basename(Urls.base(Jekyll::URL.unescape_path(template.url)).chomp('/'))
        slug.empty? || slug == '/' ? 'index' : slug
      end

      # [items, number] of each page, in order; the number is in the URL
      def slices(settings, listing, stable)
        return Paginate.stable_split(listing, settings.per_page, settings.limit) if stable

        Paginate.split(listing, settings.per_page, settings.limit).each_with_index.map { |slice, i| [slice, i + 1] }
      end

      # [urls, :max, page sizes] of a listing's pages. The sizes are those
      # of `per_page`, except on stable pages: page 1 holds what is left
      # over (or more, Paginate.stable_split), so each page's real count
      def links(first, settings, pages, stable)
        return [settings.compat.links(first, pages.size), pages.size, settings.per_page] if settings.compat

        permalink = @site.config['permalink']
        unless stable
          return [Urls::Nested.new(first.url, settings.permalink, permalink, pages.size), pages.size, settings.per_page]
        end

        numbers = pages.map(&:last)
        sizes = pages.map { |slice, _| slice.size }
        [Urls::Stable.new(first.url, settings.permalink, permalink, numbers), numbers.compact.max || 1,
         sizes.sum.zero? ? settings.per_page : sizes]
      end

      # A later page, named after the page and its number in the URL, e.g.
      # blog/index-page-2.md
      def copy(template, url, number, title)
        copy_at(template, "page-#{number}", url, title)
      end

      # A copy of the page at a URL, named after it with a suffix
      def copy_at(template, suffix, url, title)
        dir = File.dirname(template.relative_path)
        name = "#{File.basename(template.relative_path, '.*')}-#{suffix}#{template.ext}"
        page = Page.new(template, name, url, relative_path: dir == '.' ? name : File.join(dir, name))
        page.data['title'] = title
        page.data['permalink'] = page.url if template.data['permalink']
        add(page)
      end

      def add(page)
        @site.pages << page
        @generated << page
        page
      end

      # A page taken out of the site, not written
      def remove(page)
        @site.pages.delete_if { |other| other.equal?(page) }
        @generated.delete_if { |other| other.equal?(page) }
      end

      def source(template)
        template.respond_to?(:label) ? template.label : template.path
      end

      def warn_conflict(template)
        legacy = template.data['pagination']
        return unless legacy.is_a?(Hash) && legacy['enabled']

        @logger.warn "#{template.path} uses paginate: and pagination: front matter; paginate: applies"
      end
    end

    # The items of collections that Jekyll publishes, but pagination
    # templates: those with `paginate:` or `pagination: { enabled: true }`,
    # or those `skip` says to leave out (Compat#skip?)
    module Items
      def self.collect(site, names, source, logger, skip: method(:template?))
        docs = names.map { |name| name.to_s.downcase.strip }.reject(&:empty?).uniq.flat_map do |name|
          if name == 'all'
            site.collections.reject { |label, _| label == 'posts' }.values.flat_map(&:docs)
          elsif site.collections.key?(name)
            site.collections[name].docs
          else
            logger.warn "#{source}: there is no collection #{name.inspect}"
            []
          end
        end
        visible(site, docs.reject { |doc| skip.call(doc) })
      end

      def self.template?(doc)
        Settings.page?(doc) || Options.enabled?(doc)
      end

      # Published (Jekyll's rules: `published`, `future`, drafts) and not
      # `hidden: true`
      def self.visible(site, docs)
        docs.select { |doc| !doc.data['hidden'] && site.publisher.publish?(doc) }
      end
    end

    # Two pages writing the same file is an error, never an overwrite.
    # Checked before the site renders, so the pages and files every
    # generator added are there.
    module Collisions
      # The pages pagination made for a site, to check before it renders
      def self.expect(site, generated)
        @site = site
        @generated = generated
      end

      def self.check_expected(site)
        return unless site.equal?(@site)

        generated = @generated
        @site = @generated = nil
        check(site, generated)
      end

      def self.check(site, generated)
        return if generated.empty?

        generated = generated.to_h { |page| [page, true] }.compare_by_identity
        seen = {}
        writers(site).each do |item|
          path = item.destination(site.dest)
          other = seen[path]
          seen[path] = item
          next if other.nil? || !(generated.key?(item) || generated.key?(other))

          raise PaginateError, "pagination: #{describe(item)} and #{describe(other)} " \
                               "would both be written to #{path.delete_prefix(site.dest)}"
        end
      end

      def self.writers(site)
        site.pages + site.docs_to_write + site.static_files.select(&:write?)
      end

      def self.describe(item)
        if item.is_a?(Page)
          "page #{item.pager.page} of #{item.source_page.path}"
        elsif item.respond_to?(:pager) && item.pager.is_a?(Pager)
          "page #{item.pager.page} of #{item.path}"
        else
          item.respond_to?(:relative_path) ? item.relative_path.to_s : item.path.to_s
        end
      end

      private_class_method :writers, :describe
    end

    Jekyll::Hooks.register(:site, :pre_render) { |site, _payload| Collisions.check_expected(site) }
  end
end
