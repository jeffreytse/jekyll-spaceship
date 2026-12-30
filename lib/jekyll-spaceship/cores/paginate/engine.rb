# frozen_string_literal: true

module Jekyll::Spaceship
  module Paginate
    # Paginates the pages whose front matter has `paginate:` (Settings).
    #
    # A page's items go through one pipeline: collect, filter (Where),
    # sort (Order), skip `offset`, split into pages of `per_page`
    # (Paginate.split), then each page gets its URL (Urls::Nested), its
    # `paginator` (Paginator) and `page.pagination`. Page 1 is the page
    # itself; later pages are copies of it (Page).
    #
    # The steps are separate so that other configs can be translated into
    # Settings with their own URLs and paginator fields, and so that a
    # list can be split into groups, each paginated the same way.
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
        templates = @site.pages.select { |page| Settings.page?(page) && Manager.page_uses?(page, @processor) }
        templates.each { |template| paginate(template, defaults) }
        self
      end

      private

      # The defaults of every page, checked once per build
      def site_defaults
        defaults = @processor.config['defaults']
        return {} if defaults.nil?

        Settings.check(defaults).each { |error| @logger.warn "#{DEFAULTS_SOURCE}: #{error}" }
        defaults.is_a?(Hash) ? defaults : {}
      end

      def paginate(template, defaults)
        settings = Settings.new(template.data['paginate'], defaults)
        settings.errors.each { |error| @logger.warn "#{template.path}: #{error}" }
        return unless settings.valid?

        @claimed << template
        warn_conflict(template)
        items = items(template, settings)
        @logger.warn "#{template.path}: there is nothing to paginate" if items.empty?
        pages(template, settings, items, Paginate.split(items, settings.per_page, settings.limit))
      end

      def items(template, settings)
        items = Items.collect(@site, settings.items, template.path, @logger)
        items = items.select { |item| settings.where.match?(item) }
        settings.order.sort(items).drop(settings.offset)
      end

      def pages(template, settings, items, slices)
        total = slices.size
        urls = Urls::Nested.new(template.url, settings.permalink, @site.config['permalink'], total)
        title = (template.data['title'] || @site.config['title']).to_s
        slices.each_with_index do |slice, index|
          num = index + 1
          page = num == 1 ? template : copy(template, urls, num, Urls.format(settings.title, num, total, title: title))
          page.data['pagination'] = { 'source' => template.url, 'page' => num, 'total_pages' => total, 'mode' => MODE }
          page.pager = Paginator.new(page: num, total_pages: total, items: slice, per_page: settings.per_page,
                                     total_items: items.size, links: urls)
        end
      end

      # A later page, named after the page, e.g. blog/index-page-2.md
      def copy(template, urls, num, title)
        dir = File.dirname(template.relative_path)
        name = "#{File.basename(template.relative_path, '.*')}-page-#{num}#{template.ext}"
        page = Page.new(template, name, urls.link(num), relative_path: dir == '.' ? name : File.join(dir, name))
        page.data['title'] = title
        page.data['permalink'] = page.url if template.data['permalink']
        @site.pages << page
        @generated << page
        page
      end

      def warn_conflict(template)
        legacy = template.data['pagination']
        return unless legacy.is_a?(Hash) && legacy['enabled']

        @logger.warn "#{template.path} uses paginate: and pagination: front matter; paginate: applies"
      end
    end

    # The items of collections that Jekyll publishes
    module Items
      def self.collect(site, names, source, logger)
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
        visible(site, docs.reject { |doc| doc.data.key?('pagination') })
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
