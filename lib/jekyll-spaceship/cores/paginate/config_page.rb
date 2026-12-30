# frozen_string_literal: true

module Jekyll::Spaceship
  module Paginate
    # A paginated page defined in the processor config, without a source
    # file:
    #
    #   jekyll-spaceship:
    #     paginate-processor:
    #       pages:
    #         - permalink: /tags/
    #           title: Tags
    #           content: "<p>Every tag.</p>"   # Liquid and HTML
    #           paginate: { group: tags, overview: true }
    #
    # Every key but `content` is its front matter, with the site's front
    # matter defaults for its path (tags/index.html); `paginate:` is
    # `true` when not given. Without a layout it uses the built-in list
    # (Layouts).
    class ConfigPage < Jekyll::Page
      # The pages of a `pages:` list; bad entries are warned of
      def self.read(site, entries, logger)
        return [] if entries.nil?
        unless entries.is_a?(Array)
          logger.warn "#{label(nil)}: pages must be a list of pages, not #{entries.inspect}"
          return []
        end

        entries.each_with_index.filter_map do |entry, index|
          problem = problem(entry)
          next new(site, entry, index) if problem.nil?

          logger.warn "#{label(index)}: #{problem}; the page is not made"
          nil
        end
      end

      def self.problem(entry)
        return "a page must be a map of its front matter, not #{entry.inspect}" unless entry.is_a?(Hash)

        permalink = entry['permalink']
        return nil if permalink.is_a?(String) && permalink.start_with?('/')

        "it needs a permalink such as /tags/, not #{permalink.inspect}"
      end

      def self.label(index)
        "_config.yml (jekyll-spaceship: paginate-processor: pages#{index.nil? ? '' : "[#{index}]"})"
      end

      private_class_method :problem

      def initialize(site, entry, index)
        @site = site
        @base = site.source
        @index = index
        permalink = entry['permalink']
        name = File.basename(permalink)
        if permalink.end_with?('/') || !name.include?('.')
          @dir = permalink
          @name = 'index.html'
        else
          @dir = File.dirname(permalink)
          @name = name
        end
        process(@name)
        self.data = Jekyll::Utils.deep_merge_hashes({ 'paginate' => true }, entry.reject { |key, _| key == 'content' })
        self.content = entry['content'].to_s
        data.default_proc = proc { |_, key| site.frontmatter_defaults.find(relative_path, type, key) }
        Jekyll::Hooks.trigger :pages, :post_init, self
      end

      # Where it is defined, for messages
      def label
        ConfigPage.label(@index)
      end

      def path
        relative_path
      end

      def relative_path
        File.join(@dir, @name).sub(%r{\A/+}, '')
      end
    end
  end
end
