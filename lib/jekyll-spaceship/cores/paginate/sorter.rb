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
      # A string with its sort chunks, worked out once per item rather than
      # on every comparison
      Text = Struct.new(:string, :chunks)

      def self.sort(items, field, reverse)
        sorted =
          if field.nil?
            items.dup
          else
            keyed = items.each_with_index.map { |item, index| [key(value(item, field.to_s)), index, item] }
            keyed.sort { |a, b| nonzero(compare(a[0], b[0])) || (a[1] <=> b[1]) }.map(&:last)
          end
        reverse ? sorted.reverse : sorted
      end

      # The field's value, with the field name matched whatever its case;
      # nested fields are named `parent:child` (or `parent.child`).
      def self.value(item, field)
        value = Fields.dig(item, field)
        value.is_a?(Hash) ? nil : value
      end

      # A value ready to be compared many times: strings get their chunks
      def self.key(value)
        value.is_a?(String) ? Text.new(value, chunks(value)) : value
      end

      def self.compare(a, b)
        a = key(a) if a.is_a?(String)
        b = key(b) if b.is_a?(String)
        return 0 if a.nil? && b.nil?
        return -1 if a.nil?
        return 1 if b.nil?
        return compare_text(a, b) if a.is_a?(Text) && b.is_a?(Text)

        a = a.string if a.is_a?(Text)
        b = b.string if b.is_a?(Text)
        if a.respond_to?(:to_datetime) && b.respond_to?(:to_datetime) && !a.is_a?(String) && !b.is_a?(String)
          return a.to_datetime <=> b.to_datetime
        end

        (a <=> b) || compare_text(key(a.to_s), key(b.to_s))
      end

      # Natural, accent-aware and case-insensitive: "Post 9" before
      # "Post 10", "Été" with the e's. Without a collation library, letters
      # are compared without their accents (Unicode decomposition).
      def self.compare_strings(a, b)
        compare_text(key(a), key(b))
      end

      def self.compare_text(a, b)
        x = a.chunks
        y = b.chunks
        x.zip(y).each do |p, q|
          return 1 if q.nil?

          result = p.is_a?(Integer) && q.is_a?(Integer) ? p <=> q : p.to_s <=> q.to_s
          return result unless result.zero?
        end
        result = x.size <=> y.size
        result.zero? ? (a.string <=> b.string) : result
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

      private_class_method :chunks, :nonzero, :compare_text
    end
  end
end
