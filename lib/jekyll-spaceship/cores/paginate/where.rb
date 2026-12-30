# frozen_string_literal: true

module Jekyll::Spaceship
  module Paginate
    # The `where` conditions of a paginated page, read once into a test
    # for items.
    #
    #   where:
    #     category: news                 # exact value (any case), or an item of a list;
    #                                    # category is categories, tag is tags
    #     tags: [ruby, go]               # any of these; also { any: }, { all: }, { none: }
    #     title: /^Release/i             # regular expression; also { regex: }
    #     image: { exists: true }        # or { missing: true }
    #     weight: { min: 1, max: 5 }     # numbers or dates
    #     author.name: Ann               # nested fields, or author: { name: Ann }
    #     or: [{ ... }, { ... }]         # groups; also and:
    #     include: { pinned: true }      # items added whatever the rest says
    #     exclude: { tags: old }         # items left out whatever the rest says
    #
    # Strings are read as dates only by date operations (a date compared
    # with a date, min and max), and only in ISO 8601 form. A bad
    # condition is named in #errors and left out.
    class Where
      OPERATORS = %w[is any all none regex exists missing min max].freeze
      REGEX = %r{\A/(.*)/([imx]*)\z}m
      ALWAYS = ->(_) { true }
      # Jekyll puts `category`, `categories` and the folders of posts into
      # `categories`, and `tag` and `tags` into `tags`
      ALIASES = { 'category' => 'categories', 'tag' => 'tags' }.freeze

      attr_reader :errors

      def initialize(conditions)
        @errors = []
        @test = conditions.nil? ? ALWAYS : level(conditions, nil)
      end

      def match?(item)
        @test.call(item)
      end

      private

      # Every condition of a map holds, or the item is included; an
      # excluded item never matches.
      def level(conditions, path)
        unless conditions.is_a?(Hash)
          @errors << "#{path || 'where'} must be a map of fields and conditions, not #{conditions.inspect}"
          return ALWAYS
        end

        base = []
        included = excluded = nil
        conditions.each do |key, value|
          key = key.to_s
          case key
          when 'and' then base << all(groups(value, key, path))
          when 'or' then base << any(groups(value, key, path))
          when 'include' then included = any(alternatives(value, path))
          when 'exclude' then excluded = any(alternatives(value, path))
          else base << field(path ? "#{path}.#{key}" : ALIASES.fetch(key.downcase, key), value)
          end
        end
        combine(all(base), base.empty?, included, excluded)
      end

      def combine(base, no_base, included, excluded)
        selected =
          if included.nil? then base
          elsif no_base then included
          else ->(item) { base.call(item) || included.call(item) }
          end
        excluded.nil? ? selected : ->(item) { selected.call(item) && !excluded.call(item) }
      end

      # and: / or: a list of maps (a map is a list of its entries)
      def groups(value, key, path)
        value = value.map { |k, v| { k => v } } if value.is_a?(Hash)
        return value.map { |group| level(group, path) } if value.is_a?(Array)

        @errors << "#{key} must be a list of conditions, not #{value.inspect}"
        []
      end

      # include: / exclude: any of its conditions
      def alternatives(value, path)
        value = value.map { |k, v| { k => v } } if value.is_a?(Hash)
        value = [value] unless value.is_a?(Array)
        value.map { |group| level(group, path) }
      end

      def all(tests)
        ->(item) { tests.all? { |test| test.call(item) } }
      end

      def any(tests)
        ->(item) { tests.any? { |test| test.call(item) } }
      end

      def field(path, wanted)
        case wanted
        when Hash then operators(path, wanted)
        when Array then list(path, 'any', wanted)
        when nil then ->(item) { Fields.empty?(Fields.dig(item, path)) }
        else
          test = element(path, wanted)
          test.nil? ? ALWAYS : values(path) { |actual| actual.any?(&test) }
        end
      end

      # A map of operators, all of which hold; a map without any is
      # conditions on a nested field.
      def operators(path, wanted)
        keys = wanted.keys.map(&:to_s)
        return level(wanted, path) if (keys & OPERATORS).empty?

        (keys - OPERATORS).each { |key| @errors << "#{path}: unknown operator `#{key}`" }
        all(wanted.filter_map { |op, value| operator(path, op.to_s, value) if OPERATORS.include?(op.to_s) })
      end

      def operator(path, op, value)
        case op
        when 'is' then values(path) { |actual| actual.any? { |a| equal?(a, value) } }
        when 'any', 'all', 'none' then list(path, op, value)
        when 'regex' then regex_test(path, value)
        when 'exists', 'missing' then presence(path, op, value)
        else bound(path, op, value)
        end
      end

      def list(path, op, value)
        tests = [value].flatten(1).filter_map { |w| element(path, w) }
        case op
        when 'any' then values(path) { |actual| tests.any? { |t| actual.any?(&t) } }
        when 'all' then values(path) { |actual| tests.all? { |t| actual.any?(&t) } }
        else values(path) { |actual| tests.none? { |t| actual.any?(&t) } }
        end
      end

      def regex_test(path, value)
        regex = regexp(path, value.to_s)
        return ALWAYS if regex.nil?

        values(path) { |actual| actual.any? { |a| !a.is_a?(Hash) && regex.match?(a.to_s) } }
      end

      def presence(path, op, value)
        unless [true, false].include?(value)
          @errors << "#{path}: #{op} must be true or false, not #{value.inspect}"
          return ALWAYS
        end
        present = op == 'exists' ? value : !value
        ->(item) { Fields.empty?(Fields.dig(item, path)) != present }
      end

      def bound(path, op, value)
        unless value.is_a?(Numeric) || !Fields.moment(value).nil?
          @errors << "#{path}: #{op} must be a number or an ISO 8601 date, not #{value.inspect}"
          return ALWAYS
        end
        sign = op == 'min' ? 1 : -1
        values(path) do |actual|
          actual.any? do |a|
            result = compare(a, value)
            !result.nil? && result * sign >= 0
          end
        end
      end

      # The values of a field: a list's items, nothing when missing
      def values(path)
        lambda do |item|
          value = Fields.dig(item, path)
          yield(value.nil? ? [] : [value].flatten(1))
        end
      end

      # A test for one expected value: a /regex/ string or a value; nil
      # for a bad regex
      def element(path, wanted)
        if wanted.is_a?(String) && wanted.match?(REGEX)
          regex = regexp(path, wanted)
          return nil if regex.nil?

          return ->(actual) { !actual.is_a?(Hash) && regex.match?(actual.to_s) }
        end
        ->(actual) { equal?(actual, wanted) }
      end

      def regexp(path, text)
        match = text.match(REGEX)
        return Regexp.new(text) if match.nil?

        options = 0
        options |= Regexp::IGNORECASE if match[2].include?('i')
        options |= Regexp::MULTILINE if match[2].include?('m')
        options |= Regexp::EXTENDED if match[2].include?('x')
        Regexp.new(match[1], options)
      rescue RegexpError => e
        @errors << "#{path}: bad regular expression #{text} (#{e.message})"
        nil
      end

      def equal?(actual, wanted)
        return compare(actual, wanted)&.zero? || false if Fields.date?(actual) || Fields.date?(wanted)
        return actual.casecmp?(wanted) if actual.is_a?(String) && wanted.is_a?(String)
        return actual == wanted if actual.is_a?(Numeric) && wanted.is_a?(Numeric)

        actual.instance_of?(wanted.class) && actual == wanted
      end

      # A date operation, or numbers; nil when the two can't be compared
      def compare(actual, wanted)
        return actual <=> wanted if actual.is_a?(Numeric) && wanted.is_a?(Numeric)
        return nil if actual.is_a?(Numeric) || wanted.is_a?(Numeric)

        a = Fields.moment(actual)
        w = Fields.moment(wanted)
        return nil if a.nil? || w.nil?

        Fields.day?(wanted) || Fields.day?(actual) ? a.to_date <=> w.to_date : a <=> w
      end
    end
  end
end
