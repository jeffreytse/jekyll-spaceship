# frozen_string_literal: true

module Jekyll::Spaceship
  module Paginate
    # jekyll-paginate-v2's `autopages:`, translated to grouping: each kind
    # (tags, categories, collections) is a page that groups its items by
    # that field and writes only its group pages (`index: false`), one
    # page set per tag at /tag/:tag/, in the layout of the kind:
    #
    #   autopages:
    #     enabled: true
    #     tags:
    #       layouts: [autopage_tags.html]
    #       title: 'Posts tagged with :tag'
    #       permalink: /tag/:tag
    #       slugify: { mode: none, cased: false }
    #
    # The layout's own `pagination:` front matter overrides the site's
    # `pagination:` config, and its `autopages:` front matter the kind's
    # title and permalink, as with jekyll-paginate-v2. Where it differs
    # (README: "Differences from the plugins"): a name only hidden items
    # have gets no page, a kind without its layout gets no pages, titles
    # use the name as written, and URLs are escaped.
    class AutoPages
      # kind => [field grouped on, its key in `pagination:`, placeholder,
      #          default layout, title and permalink]
      KINDS = {
        'tags' => ['tags', 'tag', ':tag', 'autopage_tags.html', 'Posts tagged with :tag', '/tag/:tag'],
        'categories' => ['categories', 'category', ':cat', 'autopage_category.html', 'Posts in category :cat',
                         '/category/:cat'],
        'collections' => ['collection', 'collection', ':coll', 'autopage_collection.html', 'Posts in collection :coll',
                          '/collection/:coll']
      }.freeze

      OPTIONS = (%w[enabled] + KINDS.keys).freeze
      KIND_OPTIONS = %w[enabled layouts title permalink slugify silent].freeze
      SOURCE = '_config.yml'

      def initialize(site, logger)
        @site = site
        @logger = logger
        config = site.config['autopages']
        @config = config.is_a?(Hash) ? config : {}
      end

      def enabled?
        @config['enabled'] && !Options.site_disabled?(@site) ? true : false
      end

      # Each enabled kind: [its page, the layout's `pagination:` front
      # matter, its grouping settings, its key in `pagination:`]
      def each
        return unless enabled?

        warn_unknown(@config, OPTIONS, "#{SOURCE} (autopages)")
        KINDS.each do |kind, spec|
          config = @config[kind]
          given = config.is_a?(Hash)
          config = given ? config : {}
          warn_unknown(config, KIND_OPTIONS, label(kind)) if given
          next if config.key?('enabled') && !config['enabled']

          layout = layout_of(kind, config, spec[3], given)
          yield(*kind_page(kind, spec, config, layout)) if layout
        end
      end

      private

      def label(kind)
        "#{SOURCE} (autopages: #{kind})"
      end

      # [file name, layout] of the first of the kind's layouts that exists
      # (in the site's or the theme's _layouts, in a folder too); nil, with
      # a warning if the kind is in the config, when there is none
      def layout_of(kind, config, default, given)
        files = Array(config['layouts'] || default).map(&:to_s)
        files.each do |file|
          layout = @site.layouts[file.sub(/\.[^.\/]*\z/, '')]
          return [file, layout] if layout
        end
        @logger.warn "#{label(kind)}: there is no layout #{files.join(' or ')}; no #{kind} pages are made" if given
        nil
      end

      def kind_page(kind, spec, config, (file, layout))
        field, key, placeholder, _, title, permalink = spec
        own = layout.data['autopages'].is_a?(Hash) ? layout.data['autopages'] : {}
        page_config = layout.data['pagination'].is_a?(Hash) ? layout.data['pagination'] : {}
        title = own['title'] || config['title'] || title
        permalink = own['permalink'] || config['permalink'] || permalink
        name = layout_name(layout, file)
        level = {
          'on' => field, 'title' => title.to_s.gsub(placeholder, ':name'), 'layout' => name, 'sort' => 'none',
          'permalink' => Urls.trailing_slash(permalink.to_s.gsub(placeholder, ':group')), 'slugify' => slugify(config)
        }
        grouping = { 'group' => level, 'index' => false }
        grouping['collections'] = @site.collections.keys if kind == 'collections'
        [Template.new(@site, layout, file, name, label(kind)), page_config, grouping, key]
      end

      # The layout's name in site.layouts: its path in _layouts, without
      # the extension (jekyll-paginate-v2 #237: layouts in folders)
      def layout_name(layout, file)
        @site.layouts.key(layout) || File.basename(file, '.*')
      end

      # jekyll-paginate-v2 slugifies the lower-cased name, so `cased` makes
      # no difference to its URLs
      def slugify(config)
        value = config['slugify']
        mode = value.is_a?(Hash) ? value['mode'] : nil
        { 'mode' => mode.nil? ? 'none' : mode.to_s, 'cased' => false }
      end

      def warn_unknown(config, known, source)
        (config.keys.map(&:to_s) - known).each do |key|
          @logger.warn "#{source}: unknown autopages option `#{key}` is ignored"
        end
      end

      # The page a kind's group pages are copies of: the layout's front
      # matter (as jekyll-paginate-v2's autopages have it), without content.
      # It is not written (`index: false`).
      class Template < Jekyll::Page
        attr_reader :label

        def initialize(site, layout, file, name, label)
          @site = site
          @base = site.source
          @dir = '/'
          @name = 'index.html'
          @label = label
          process(@name)
          layout_path = File.join('_layouts', file)
          self.data = Page.deep_dup(layout.data).merge(
            'layout' => name, 'permalink' => '/', 'autopage' => { 'layout_path' => layout_path }
          )
          data.default_proc = proc { |_, key| site.frontmatter_defaults.find(layout_path, type, key) }
          self.content = ''
        end

        def layout_path
          data['autopage']['layout_path']
        end

        def url
          '/'
        end

        def path
          @label
        end
      end
    end
  end
end
