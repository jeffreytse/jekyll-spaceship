# frozen_string_literal: true

require 'date'

module Jekyll::Spaceship
  module Paginate
    # Reading an item's front matter fields, for filters and sorting.
    module Fields
      # ISO 8601: a date, optionally with a time and a zone
      ISO_DATE = /\A\d{4}-\d{2}-\d{2}(?:[T ]\d{2}:\d{2}(?::\d{2}(?:\.\d+)?)?(?:Z|[+-]\d{2}:?\d{2})?)?\z/
      DATE_ONLY = /\A\d{4}-\d{2}-\d{2}\z/

      # The value at a field path, with each name matched whatever its
      # case; nested fields are named `parent.child` (or `parent:child`).
      # nil when missing. A document's `date` is its date.
      def self.dig(item, path)
        value = item.data
        path.to_s.split(/[:.]/).each do |name|
          return nil unless value.is_a?(Hash)

          key = name.strip
          key = value.keys.find { |k| k.to_s.casecmp?(key) } unless value.key?(key)
          return nil if key.nil?

          value = value[key]
        end
        value = item.date if value.nil? && path.to_s.casecmp?('date') && item.respond_to?(:date)
        value
      end

      # nil, an empty or blank string, an empty list or map
      def self.empty?(value)
        return true if value.nil?
        return value.strip.empty? if value.is_a?(String)

        value.respond_to?(:empty?) && value.empty?
      end

      def self.date?(value)
        value.is_a?(Date) || value.is_a?(Time)
      end

      # A date, time or ISO 8601 string as a DateTime; nil for anything
      # else, so other strings are never read as dates.
      def self.moment(value)
        return value.to_datetime if date?(value)
        return nil unless value.is_a?(String) && value.strip.match?(ISO_DATE)

        DateTime.iso8601(value.strip.sub(' ', 'T'))
      rescue ArgumentError
        nil
      end

      # Whether a date value has no time: a Date or a YYYY-MM-DD string
      def self.day?(value)
        (value.is_a?(Date) && !value.is_a?(DateTime)) || (value.is_a?(String) && value.strip.match?(DATE_ONLY))
      end
    end
  end
end
