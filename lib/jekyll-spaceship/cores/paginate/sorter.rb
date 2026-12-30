# frozen_string_literal: true

require 'date'

module Jekyll::Spaceship
  module Paginate
    # Sorts items by a front matter field.
    #
    # Items are sorted ascending, missing values first, and equal ones keep
    # the order they were given in (Jekyll's: date, then path). `reverse`
    # turns the whole order around, so newest first lists equal dates in
    # the reverse of Jekyll's order, as jekyll-paginate does.
    module Sorter
      # keep the order the items come in, e.g. a collection's manual `order`
      KEEP = 'none'

      def self.sort(items, field, reverse)
        sorted =
          if field.nil? || field.to_s.strip.downcase == KEEP
            items.dup
          else
            keyed = items.each_with_index.map { |item, index| [value(item, field.to_s), index, item] }
            keyed.sort { |a, b| nonzero(compare(a[0], b[0])) || (a[1] <=> b[1]) }.map(&:last)
          end
        reverse ? sorted.reverse : sorted
      end

      # The field's value, with the field name matched whatever its case;
      # nested fields are named `parent:child` (or `parent.child`).
      def self.value(item, field)
        value = item.data
        field.split(/[:.]/).each do |name|
          return nil unless value.is_a?(Hash)

          key = name.strip
          key = value.keys.find { |k| k.to_s.casecmp?(key) } unless value.key?(key)
          return nil if key.nil?

          value = value[key]
        end
        value = item.date if value.nil? && field.casecmp?('date') && item.respond_to?(:date)
        value.is_a?(Hash) ? nil : value
      end

      def self.compare(a, b)
        return 0 if a.nil? && b.nil?
        return -1 if a.nil?
        return 1 if b.nil?
        return compare_strings(a, b) if a.is_a?(String) && b.is_a?(String)

        if a.respond_to?(:to_datetime) && b.respond_to?(:to_datetime) && !a.is_a?(String) && !b.is_a?(String)
          return a.to_datetime <=> b.to_datetime
        end

        (a <=> b) || compare_strings(a.to_s, b.to_s)
      end

      # Natural, accent-aware and case-insensitive: "Post 9" before
      # "Post 10", "Été" with the e's. Without a collation library, letters
      # are compared without their accents (Unicode decomposition).
      def self.compare_strings(a, b)
        x = chunks(a)
        y = chunks(b)
        x.zip(y).each do |p, q|
          return 1 if q.nil?

          result = p.is_a?(Integer) && q.is_a?(Integer) ? p <=> q : p.to_s <=> q.to_s
          return result unless result.zero?
        end
        result = x.size <=> y.size
        result.zero? ? (a <=> b) : result
      end

      def self.chunks(string)
        plain = string.unicode_normalize(:nfkd).gsub(/\p{Mn}/, '').downcase
        plain.scan(/\d+|\D+/).map { |part| part.match?(/\A\d/) ? part.to_i : part }
      rescue ArgumentError, Encoding::CompatibilityError
        [string.downcase]
      end

      def self.nonzero(value)
        value.nil? || value.zero? ? nil : value
      end

      private_class_method :chunks, :nonzero
    end
  end
end
