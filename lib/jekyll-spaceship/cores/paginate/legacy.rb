# frozen_string_literal: true

module Jekyll::Spaceship
  module Paginate
    # The config of jekyll-paginate and jekyll-paginate-v2, translated onto
    # the engine (Engine): each paginated page gets Settings, and a Compat
    # with what the plugin does that the new config doesn't (its URLs, page
    # files, sort and `paginator` fields), so a site gets the same files,
    # URLs and `paginator` as with the plugin.
    #
    # - jekyll-paginate: `paginate` and `paginate_path` in _config.yml
    #   paginate the posts on the index.html deepest in the folders of
    #   paginate_path (V1);
    # - jekyll-paginate-v2: a page with `pagination: enabled: true`, with
    #   the `pagination:` site config as its defaults (V2), and the pages
    #   of `autopages:` (AutoPages), grouping onto the same engine.
    #
    # It steps aside while either plugin is loaded.
    class Legacy
      OTHER_PLUGINS = {
        'jekyll-paginate' => -> { defined?(::Jekyll::Paginate::Pagination) },
        'jekyll-paginate-v2' => -> { defined?(::Jekyll::PaginateV2) }
      }.freeze

      # The jekyll-paginate-v2 filters: every value listed is needed. The
      # field's values are split at `,` and `;` (Jekyll splits the strings
      # of categories and tags at spaces), and a locale string at spaces too
      FILTERS = { 'category' => ['categories', '[;,]'], 'tag' => ['tags', '[;,]'], 'locale' => ['locale', '[;,\s]'] }.freeze

      # engine: the Engine that paginated the `paginate:` pages; the
      # pages it made or paginated are not jekyll-paginate-v2's
      def initialize(site, processor, engine)
        @site = site
        @processor = processor
        @engine = engine
        @claimed = (engine.claimed + engine.generated).to_h { |page| [page, true] }.compare_by_identity
        @logger = Logger.new('PaginateProcessor')
      end

      def run
        v1 = v1_per_page
        templates = v2_templates
        autopages = AutoPages.new(@site, @logger)
        return if v1.nil? && templates.empty? && !autopages.enabled?
        return if step_aside?

        warn_unknown(Options.site(@site), '_config.yml')
        paginate_v1(v1) if v1
        templates.each { |template| paginate_v2(template) }
        autopages.each { |template, page_config, grouping, key| paginate_autopages(template, page_config, grouping, key) }
      end

      # The `where:` of jekyll-paginate-v2's category, tag and locale
      # options (nil without them): each value a word of the field
      def self.where(options)
        conditions = FILTERS.filter_map do |name, (field, separator)|
          words = Legacy.words(options[name])
          words -= ['posts'] if name == 'category' # every post, as jekyll-paginate-v2
          next if words.empty?

          [field, { 'all' => words.map { |word| "/(?:\\A|#{separator})\\s*#{Regexp.escape(word)}\\s*(?:#{separator}|\\z)/i" } }]
        end
        conditions.empty? ? nil : conditions.to_h
      end

      # The lower-cased words of a list or a string such as "a, b; c"; a
      # value of any other type (a number, nil in a list) never raises
      def self.words(value)
        list = value.is_a?(Array) ? value : [value]
        list.compact.flat_map { |v| v.to_s.split(/[;,]/) }.map { |v| v.strip.downcase }.reject(&:empty?)
      end

      def self.warned?
        warned = @warned
        @warned = true
        warned
      end

      def self.reset_warning
        @warned = nil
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
        if @claimed.key?(template)
          @logger.warn "#{template.path} uses paginate: front matter; `paginate: #{@site.config['paginate']}` " \
                       'in _config.yml does not apply to it'
          return
        end
        # its own `pagination:` front matter wins
        return if Options.enabled?(template) || !Manager.page_uses?(template, @processor)

        if Items.visible(@site, @site.posts.docs).empty?
          @logger.warn "#{template.path}: there are no posts to paginate"
          return
        end
        compat = Compat::V1.new(@site.config['paginate_path'])
        @engine.paginate(template, Settings.new({ 'collections' => ['posts'], 'per_page' => per_page }, {}, compat: compat))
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

      # --- jekyll-paginate-v2: `pagination:` ----------------------------

      def v2_templates
        return [] if Options.site_disabled?(@site)

        @site.pages.select { |page| Options.enabled?(page) && !@claimed.key?(page) }
      end

      def paginate_v2(template)
        page_config = Options.page(template)
        warn_unknown(page_config, template.path)
        return unless Manager.page_uses?(template, @processor)

        paginate(template, Options.merge(Options.site(@site), page_config))
      end

      # The group pages of an autopages kind, with the options of the
      # layout's `pagination:` front matter, which they have in their own;
      # the layout's `jekyll-spaceship:` front matter can turn them off
      def paginate_autopages(template, page_config, grouping, key)
        warn_unknown(page_config, template.layout_path)
        return unless Manager.page_uses?(template, @processor)

        options = Options.merge(Options.site(@site), page_config)
        template.data['pagination'] = options
        paginate(template, options, grouping, key)
      end

      # A page paginated with jekyll-paginate-v2's options (merged);
      # grouping: the group settings of an autopages kind (AutoPages), key:
      # its key in `pagination:` (tag, category, collection)
      def paginate(template, options, grouping = nil, key = nil)
        source = template.path
        per_page = options['per_page'].to_i
        unless per_page.positive?
          @logger.warn "#{source}: per_page must be a positive number, not #{options['per_page'].inspect}"
          return
        end
        @logger.info "#{source}: #{options.reject { |k, _| k == 'debug' }.inspect}" if options['debug']
        compat = Compat::V2.new(@site, options, trail_size(options['trail'], source), autopage: key)
        settings = Settings.new(settings_of(options, per_page).merge(grouping.to_h), {}, compat: compat)
        settings.errors.each { |error| @logger.warn "#{source}: #{error}" }
        @engine.paginate(template, settings)
      end

      def settings_of(options, per_page)
        names = options['collection']
        names = names.is_a?(String) ? names.split(/[;,\s]/) : Array(names).map(&:to_s)
        names = names.map(&:strip).reject(&:empty?)
        {
          'collections' => names.empty? ? ['posts'] : names, 'per_page' => per_page, 'where' => Legacy.where(options),
          'offset' => [options['offset'].to_i, 0].max, 'limit' => [options['limit'].to_i, 0].max
        }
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

      # --- shared --------------------------------------------------------

      def step_aside?
        loaded = OTHER_PLUGINS.select { |_, check| check.call }.keys
        return false if loaded.empty?

        unless Legacy.warned?
          names = loaded.join(' and ')
          @logger.warn "#{names} is loaded, so jekyll-spaceship does not paginate. To switch, remove " \
                       "#{names} from your Gemfile and from `plugins:` in _config.yml; nothing else changes."
        end
        true
      end

      def warn_unknown(config, source)
        Options.unknown(config).each do |key|
          hint = Options::PAGINATE_FILTERS.include?(key) ? '; use paginate: front matter, whose where: filters any field' : ''
          @logger.warn "#{source}: unknown pagination option `#{key}` is ignored#{hint}"
        end
        return unless config['sort_field'].to_s.strip.casecmp?('none')

        @logger.warn "#{source}: sort_field: none is not a jekyll-paginate-v2 option; use paginate: front matter " \
                     'with sort: none to keep the collection order'
      end
    end
  end
end
