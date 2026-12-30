# frozen_string_literal: true

require 'cgi'

module Jekyll::Spaceship
  module Paginate
    # What {% pagination %} (Tag) and {% list_nav %} (ListNav::Tag) share:
    # their `key: value` arguments and their labels in
    # `_data/pagination.yml`. Escape is for the markup they render.
    module TagHelpers
      # h: text escaped for HTML, a private method of the modules that
      # extend this
      module Escape
        private

        def h(value)
          CGI.escapeHTML(value.to_s)
        end
      end

      private

      # The tag's `key: value` arguments, a warning for those not `known`
      def read_arguments(markup, known)
        @arguments = {}
        markup.scan(Liquid::TagAttributes) { |key, value| @arguments[key] = argument(key, value) }
        unknown = @arguments.keys - known
        Logger.new('PaginateProcessor').warn "{% #{tag_name} %}: unknown option `#{unknown.join('`, `')}` is ignored" unless unknown.empty?
      end

      # An argument's value, evaluated as it renders
      def argument(_key, value)
        Liquid::Expression.parse(value)
      end

      # The arguments that have a value on this page
      def arguments(context)
        @arguments.transform_values { |value| context.evaluate(value) }.reject { |_, value| value.nil? }
      end

      # The labels of `names` in `_data/pagination.yml`, under `key` (nil:
      # at the top): for every language, then under the page's or site's
      # `lang`, which wins
      def data_labels(site, page, names, key = nil)
        data = site.data['pagination']
        return {} unless data.is_a?(Hash)

        lang = page['lang'] || site.config['lang']
        own = lang && data[lang.to_s].is_a?(Hash) ? data[lang.to_s] : {}
        (key ? [data[key], own[key]] : [data, own]).select { |values| values.is_a?(Hash) }.reduce({}, :merge)
                                                    .select { |name, value| names.include?(name) && value.is_a?(String) }
      end
    end
  end
end
