# frozen_string_literal: true

require 'date'
require 'json'

module Jekyll::Spaceship
  module Paginate
    # Extra output formats of paginated pages:
    #
    #   formats: [html, json]            # html is always written
    #   fields: [url, title, date, excerpt]
    #
    # Each paginated page gets a JSON file next to it (json_url) with its
    # items, its page navigation and, on grouped pages, its group. Keys
    # come in a fixed order; dates are ISO 8601; URLs leave out the
    # baseurl, like `paginator`'s.
    module Formats
      KNOWN = %w[html json].freeze
      FIELDS = %w[url title date excerpt].freeze

      # [formats, errors]
      def self.parse(value)
        list = value.is_a?(String) ? value.split(/[,\s]+/) : Array(value)
        errors = []
        formats = list.map { |f| f.to_s.strip.downcase }.reject(&:empty?).select do |format|
          KNOWN.include?(format).tap { |known| errors << "formats: unknown format `#{format}` is ignored" unless known }
        end
        [(['html'] + formats).uniq, errors]
      end

      # The URL of a page's JSON file: index.json in a folder (/blog/ ->
      # /blog/index.json), else the page's with .json for its extension
      # (/blog/page/2.html, /blog/page/2 -> /blog/page/2.json)
      def self.json_url(url)
        return "#{url}index.json" if url.end_with?('/')

        name = File.basename(url)
        dir = url.delete_suffix(name)
        "#{dir}#{name.include?('.') ? name.sub(/\.[^.]*\z/, '') : name}.json"
      end

      # values: the paginator's Liquid values
      def self.json(values, fields)
        doc = {
          'items' => Array(values['items']).map { |item| item.is_a?(Hash) ? value(item) : item(item, fields) },
          'pagination' => {
            'page' => values['page'], 'total_pages' => values['total_pages'], 'total_items' => values['total_items'],
            'url' => values['url'], 'previous' => link(values['previous']), 'next' => link(values['next'])
          }
        }
        if values['group']
          doc['group'] = value(values['group'])
          doc['groups'] = value(values['groups'])
        end
        JSON.generate(doc)
      end

      def self.item(item, fields)
        fields.to_h do |field|
          raw =
            case field
            when 'url' then item.respond_to?(:url) ? item.url : nil
            when 'excerpt' then excerpt(item)
            else Fields.dig(item, field)
            end
          [field, value(raw)]
        end
      end

      def self.value(raw)
        case raw
        when nil, true, false, Numeric, String then raw
        when DateTime, Time then raw.to_datetime.iso8601
        when Date then raw.iso8601
        when Hash then raw.to_h { |k, v| [k.to_s, value(v)] }
        when Array then raw.map { |v| value(v) }
        else raw.to_s
        end
      end

      def self.excerpt(item)
        excerpt = item.data['excerpt']
        excerpt.nil? ? nil : excerpt.to_s.strip
      end

      def self.link(link)
        link && { 'num' => link['num'], 'url' => link['url'], 'json' => json_url(link['url']) }
      end

      private_class_method :excerpt, :link

      # The JSON file of a paginated page, written with the site's pages.
      # Its contents are made when it renders, after the items have been
      # (excerpts).
      class JsonPage < Jekyll::Page
        def initialize(page, fields)
          @site = page.site
          @base = @site.source
          @page = page
          @fields = fields
          @url = Formats.json_url(page.url)
          @name = 'index.json'
          @dir = File.dirname(@url)
          process(@name)
          self.data = { 'layout' => nil, 'sitemap' => false }
          self.content = ''
        end

        def relative_path
          "#{@page.relative_path}.json"
        end

        def source_page
          @page
        end

        def render_with_liquid?
          false
        end

        def place_in_layout?
          false
        end

        def trigger_hooks(hook_name, *args)
          self.content = Formats.json(@page.pager.to_liquid, @fields) if hook_name == :pre_render
          super
        end
      end
    end
  end
end
