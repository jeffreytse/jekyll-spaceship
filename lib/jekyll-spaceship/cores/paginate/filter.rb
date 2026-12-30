# frozen_string_literal: true

require 'date'

module Jekyll::Spaceship
  module Paginate
    # Filters items by their front matter.
    #
    # jekyll-paginate-v2's `category`, `tag` and `locale` need every value
    # listed; spaceship adds `*_any` and `*_none`, `where` for any field,
    # and `year` / `date_from` / `date_to`.
    module Filter
      # option => the front matter field it reads
      FIELDS = {
        'category' => 'categories',
        'tag' => 'tags',
        'locale' => 'locale'
      }.freeze

      def self.apply(items, options)
        items.select { |item| keep?(item, options) }
      end

      def self.keep?(item, options)
        FIELDS.all? { |name, field| terms?(item, field, name, options) } &&
          where?(item, options['where']) && dates?(item, options)
      end

      def self.terms?(item, field, name, options)
        values = nil
        read = -> { values ||= words(item.data[field], /[;,\s]/) }
        all = words(options[name])
        all -= ['posts'] if name == 'category' # every post, as jekyll-paginate-v2
        return false unless (all - read.call).empty?

        any = words(options["#{name}_any"])
        return false unless any.empty? || any.intersect?(read.call)

        none = words(options["#{name}_none"])
        none.empty? || !none.intersect?(read.call)
      end

      # Lower-cased words of a list or a string such as "a, b; c" (front
      # matter strings are split at spaces too, as jekyll-paginate-v2 does);
      # a value of any other type (a number, nil in a list) never raises.
      def self.words(value, separator = /[;,]/)
        list = value.is_a?(Array) ? value : [value]
        list = list.compact.map(&:to_s)
        list = list.flat_map { |v| v.split(separator) } if value.is_a?(String)
        list.flat_map { |v| v.split(/[;,]/) }.map { |v| v.strip.downcase }.reject(&:empty?)
      end

      def self.where?(item, conditions)
        return true unless conditions.is_a?(Hash)

        conditions.all? do |field, wanted|
          actual = Sorter.value(item, field.to_s)
          wanted_list = Array(wanted).map { |v| v.to_s.downcase }
          Array(actual).any? { |v| wanted_list.include?(v.to_s.downcase) }
        end
      end

      def self.dates?(item, options)
        year = options['year']
        from = date(options['date_from'])
        to = date(options['date_to'])
        return true if year.nil? && from.nil? && to.nil?

        day = date(item.data['date'])
        return false if day.nil?

        (year.nil? || Array(year).map(&:to_i).include?(day.year)) &&
          (from.nil? || day >= from) && (to.nil? || day <= to)
      end

      def self.date(value)
        return value.to_date if value.respond_to?(:to_date) && !value.is_a?(String)
        return nil if value.nil? || value.to_s.strip.empty?

        Date.parse(value.to_s)
      rescue ArgumentError
        nil
      end
    end
  end
end
