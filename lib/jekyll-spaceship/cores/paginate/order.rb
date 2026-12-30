# frozen_string_literal: true

module Jekyll::Spaceship
  module Paginate
    # The `sort` of a paginated page: fields compared in turn, a leading
    # `-` for descending, then the order the items came in (stable).
    #
    #   sort: -date
    #   sort: [-pinned, -date, title]
    #   sort: { by: [series, title], empty: first, reverse: true }
    #   sort: none                       # the collection's own order
    #
    # Strings compare in natural, accent-aware order (Sorter.compare).
    # Empty values go last whatever the direction, or first with
    # `empty: first`.
    class Order
      OPTIONS = %w[by empty reverse].freeze
      # keep the order the items come in, e.g. a collection's manual `order`
      KEEP = 'none'

      attr_reader :errors

      def initialize(spec)
        @errors = []
        @empty_last = true
        reverse = false
        if spec.is_a?(Hash)
          (spec.keys.map(&:to_s) - OPTIONS).each { |key| @errors << "unknown sort option `#{key}`" }
          @empty_last = empty_last(spec['empty'])
          reverse = spec['reverse'] ? true : false
          spec = spec['by']
        end
        @keys = keys(spec, reverse)
      end

      def sort(items)
        return items.dup if @keys.empty?

        keyed = items.each_with_index.map { |item, index| [@keys.map { |key| value(item, key[0]) }, index, item] }
        keyed.sort { |a, b| compare(a, b) }.map(&:last)
      end

      private

      def keys(spec, reverse)
        list = spec.is_a?(String) ? spec.split(',') : spec
        unless list.is_a?(Array) && list.all? { |key| key.is_a?(String) }
          @errors << "sort must be a field, a list of fields or a map with by:, not #{spec.inspect}" unless spec.nil?
          return []
        end
        list = list.map(&:strip).reject(&:empty?)
        return [] if list.map(&:downcase) == [KEEP]

        list.map { |key| [key.delete_prefix('-').strip, key.start_with?('-') ^ reverse] }
      end

      def empty_last(value)
        return true if value.nil? || value.to_s == 'last'
        return false if value.to_s == 'first'

        @errors << "sort: empty must be first or last, not #{value.inspect}"
        true
      end

      # The value to compare, made ready once per item; nil when empty
      def value(item, field)
        value = Fields.dig(item, field)
        value.is_a?(Hash) || Fields.empty?(value) ? nil : Sorter.key(value)
      end

      def compare(a, b)
        @keys.each_with_index do |(_, descending), index|
          x = a[0][index]
          y = b[0][index]
          x_empty = x.nil?
          y_empty = y.nil?
          next if x_empty && y_empty
          return (x_empty ? 1 : -1) * (@empty_last ? 1 : -1) if x_empty || y_empty

          result = Sorter.compare(x, y)
          return descending ? -result : result unless result.zero?
        end
        a[1] <=> b[1]
      end
    end
  end
end
