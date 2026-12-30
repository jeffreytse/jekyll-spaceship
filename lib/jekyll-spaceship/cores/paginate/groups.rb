# frozen_string_literal: true

module Jekyll::Spaceship
  module Paginate
    # Grouping: a list split by a front matter field into groups, each
    # paginated like the list (Engine). Levels nest:
    #
    #   group: tags
    #   group: [category, subcategory]
    #   group: { on: date, by: month }
    #   group: { on: title, by: letter, other: "0-9", where: { none: [misc] } }
    #
    # A list field puts an item in a group per value. Values are trimmed;
    # their case (and Unicode form) is folded for identity, and the first
    # spelling seen names the group. Values that slug the same are never
    # merged: they get unique slugs (Slugs).
    module Groups
      # One level of a grouping
      class Level
        OPTIONS = %w[on by other where permalink title layout sort slugify stable].freeze
        DATES = { 'year' => '%Y', 'month' => '%Y-%m', 'day' => '%Y-%m-%d' }.freeze
        BY = (DATES.keys + ['letter']).freeze
        SORTS = %w[name -name count -count none].freeze
        SLUG_MODES = %w[raw default pretty ascii latin none].freeze

        # stable: true or false, or nil for the page's
        attr_reader :errors, :field, :by, :other, :permalink, :title, :layout, :sort, :stable

        def initialize(spec)
          @errors = []
          spec = { 'on' => spec } if spec.is_a?(String)
          unless spec.is_a?(Hash)
            @errors << "group must be a field name or a map with on:, not #{spec.inspect}"
            return
          end
          # YAML 1.1 reads an `on:` key as true
          read(spec.transform_keys { |key| key == true ? 'on' : key.to_s })
        end

        def valid?
          !@field.nil?
        end

        def date?
          DATES.key?(@by)
        end

        # [key, name] of each group of an item, once per key
        def keys(item)
          value = Fields.dig(item, Where::ALIASES.fetch(@field.downcase, @field))
          values = value.nil? ? [] : [value].flatten(1)
          values.filter_map { |v| key_of(v) }.uniq(&:first)
        end

        # Whether a group of this name is kept (where:)
        def keep?(name)
          @where.nil? || @where.match?(Value.new({ 'value' => name }))
        end

        # The slug of a group's name: a date path for dates (2024/05),
        # else Jekyll's slugify (readable Unicode in the default mode), or
        # the name with spaces as hyphens when nothing is left of it.
        def slug(name)
          return name.tr('-', '/') if date?

          slug = Jekyll::Utils.slugify(name, mode: @slug_mode, cased: @slug_cased)
          slug.empty? ? Jekyll::Utils.slugify(name, mode: 'raw') : slug
        end

        private

        Value = Struct.new(:data)

        def read(spec)
          (spec.keys - OPTIONS).each { |key| @errors << "unknown group option `#{key}`" }
          field = spec['on']
          if field.is_a?(String) && !field.strip.empty?
            @field = field.strip
          else
            @errors << "group needs a field name in on:, not #{field.inspect}"
          end
          @by = by_of(spec['by'])
          @other = spec['other'].nil? ? '0-9' : spec['other'].to_s
          read_where(spec)
          @permalink = text(spec, 'permalink')
          @title = text(spec, 'title')
          @layout = text(spec, 'layout')
          @sort = sort_of(spec['sort'])
          @stable = stable_of(spec['stable'])
          read_slugify(spec['slugify'])
        end

        def by_of(value)
          return nil if value.nil?
          return value.to_s if BY.include?(value.to_s)

          @errors << "by must be year, month, day or letter, not #{value.inspect}"
          nil
        end

        def read_where(spec)
          return unless spec.key?('where')

          @where = Where.new('value' => spec['where'])
          @where.errors.each { |error| @errors << "where: #{error.delete_prefix('value: ')}" }
        end

        def sort_of(value)
          return date? ? '-name' : 'name' if value.nil?
          return value.to_s.strip if SORTS.include?(value.to_s.strip)

          @errors << "sort must be one of #{SORTS.join(', ')}, not #{value.inspect}"
          sort_of(nil)
        end

        def stable_of(value)
          return value if [nil, true, false].include?(value)

          @errors << "stable must be true or false, not #{value.inspect}"
          nil
        end

        def read_slugify(value)
          @slug_mode = 'default'
          @slug_cased = false
          return if value.nil?

          mode, cased = value.is_a?(Hash) ? [value['mode'], value['cased']] : [value, false]
          if SLUG_MODES.include?(mode.to_s)
            @slug_mode = mode.to_s
            @slug_cased = cased ? true : false
          else
            @errors << "slugify must be one of #{SLUG_MODES.join(', ')} (or { mode:, cased: }), not #{value.inspect}"
          end
        end

        def text(spec, key)
          value = spec[key]
          return nil if value.nil?
          return value if value.is_a?(String) && !value.strip.empty?

          @errors << "#{key} must be text, not #{value.inspect}"
          nil
        end

        def key_of(value)
          return nil if value.is_a?(Hash) || value.is_a?(Array)
          return date_key(value) if date?

          text = value.to_s.strip
          return nil if text.empty?

          name = @by == 'letter' ? letter(text) : text
          [Groups.fold(name), name]
        end

        def date_key(value)
          moment = Fields.moment(value)
          return nil if moment.nil?

          name = moment.strftime(DATES[@by])
          [name, name]
        end

        # The first letter without its accents (É: E), upper case; a
        # letter that decomposes into several (Hangul) is kept whole
        def letter(text)
          char = text[0]
          plain = char.unicode_normalize(:nfd).gsub(/\p{M}/, '')
          char = plain if plain.length == 1
          char.match?(/\p{L}/) ? char.upcase : @other
        rescue ArgumentError, Encoding::CompatibilityError
          @other
        end
      end

      # A group: its name, slug and items, its level (from 1), its parent
      # group and its child groups. `url` is set by the engine.
      class Group
        attr_reader :name, :key, :level, :parent, :items, :children
        attr_accessor :slug, :url, :seen
        # the groups of its level under its parent, and its place in them
        attr_reader :siblings, :index

        def initialize(name, key, level, parent)
          @name = name
          @key = key
          @level = level
          @parent = parent
          @items = []
          @children = []
        end

        def count
          @items.size
        end

        # Its siblings (itself among them, at `index`)
        def place(siblings, index)
          @siblings = siblings
          @index = index
        end

        # This group and its parents, from the first level
        def path
          parent.nil? ? [self] : parent.path + [self]
        end

        # { name, slug, url, count, level }: an overview item, or a
        # previous / next group in group navigation
        def entry
          { 'name' => name, 'slug' => slug, 'url' => url, 'count' => count, 'level' => level }
        end

        # entry, with the previous, next, first and last of its siblings
        # (entries, or nil)
        def navigation
          list = siblings || [self]
          index = siblings ? @index : 0
          near = ->(i) { i.nil? || i.negative? || i >= list.size ? nil : list[i].entry }
          entry.merge('previous' => near.call(index - 1), 'next' => near.call(index + 1),
                      'first' => near.call(0), 'last' => near.call(list.size - 1))
        end
      end

      # Slugs made unique among siblings
      module Slugs
        # names in first-seen order => [slugs, collisions]: a name whose
        # slug is taken gets the next free `slug-n`; collisions are
        # [slug, names, their slugs] for each slug several names have.
        def self.assign(names, &slug_of)
          bases = names.map(&slug_of)
          slugs = Array.new(names.size)
          taken = {}
          bases.each_with_index do |base, index|
            next if taken[base]

            taken[base] = true
            slugs[index] = base
          end
          bases.each_with_index do |base, index|
            next if slugs[index]

            num = 2
            num += 1 while taken["#{base}-#{num}"]
            slugs[index] = "#{base}-#{num}"
            taken[slugs[index]] = true
          end
          collisions = names.each_index.group_by { |index| bases[index] }.select { |_, all| all.size > 1 }
          [slugs, collisions.map { |base, all| [base, all.map { |i| names[i] }, all.map { |i| slugs[i] }] }]
        end
      end

      # A permalink or title pattern with a group's values filled in, in
      # one pass (Urls.format): :group, :name, :group1, :name1, ... and
      # :title (given, else left)
      def self.format(pattern, group, title = nil)
        Urls.format(pattern, nil, title: title, group: group)
      end

      # Case and Unicode form folded, for a value's identity
      def self.fold(text)
        text = text.unicode_normalize(:nfc)
        text.downcase(:fold)
      rescue ArgumentError, Encoding::CompatibilityError
        text.downcase
      end

      # The groups of `items` (in their order) at each level, sorted.
      # found_in: the same items in the order that decides which spelling
      # names a group and which slug comes first (the collection's order,
      # so new items don't rename groups); warnings: collisions are added.
      #
      # Linear in items and levels: each item's keys are read once per
      # level and group it is in, and found_in is read in one pass per
      # level, bucketed per group, not once per group.
      def self.split(items, levels, found_in: items, warnings: [], parent: nil)
        depth = parent.nil? ? 0 : parent.level
        level = levels[depth]
        return [] if level.nil?

        keys = {}.compare_by_identity
        groups = discover(level, found_in, keys, parent)
        items.each { |item| (keys[item] || level.keys(item)).each { |key, _| groups[key]&.items&.push(item) } }
        list = groups.values.reject { |group| group.items.empty? }
        slug(level, list, warnings)
        list = order(level, list)
        list.each_with_index { |group, index| group.place(list, index) }
        # below the last level, no children
        return list if list.empty? || levels[depth + 1].nil?

        found = bucket(items, found_in, keys, groups)
        list.each do |group|
          group.children.concat(split(group.items, levels, found_in: found[group], warnings: warnings, parent: group))
        end
        list
      end

      # The groups of found_in's items, in the order they are found; keys:
      # each item's keys are kept
      def self.discover(level, found_in, keys, parent)
        groups = {}
        found_in.each do |item|
          (keys[item] = level.keys(item)).each do |key, name|
            next if groups.key?(key) || !level.keep?(name)

            groups[key] = Group.new(name, key, parent.nil? ? 1 : parent.level + 1, parent)
            groups[key].seen = groups.size
          end
        end
        groups
      end

      # The items of found_in in each group, in their order, in one pass
      def self.bucket(items, found_in, keys, groups)
        members = items.to_h { |item| [item, true] }.compare_by_identity
        found = Hash.new { |hash, group| hash[group] = [] }.compare_by_identity
        found_in.each do |item|
          next unless members.key?(item)

          keys[item].each do |key, _|
            group = groups[key]
            found[group] << item if group
          end
        end
        found
      end

      def self.slug(level, list, warnings)
        slugs, collisions = Slugs.assign(list.map(&:name)) { |name| level.slug(name) }
        list.zip(slugs).each { |group, slug| group.slug = slug }
        collisions.each do |base, names, given|
          warnings << "#{names[0..-2].join(', ')} and #{names.last} have the same slug `#{base}`: " \
                      "they get #{given[0..-2].map { |s| "`#{s}`" }.join(', ')} and `#{given.last}`"
        end
      end

      def self.order(level, list)
        sort = level.sort
        return list.sort_by(&:seen) if sort == 'none'

        by_name = ->(a, b) { nonzero(Sorter.compare_strings(a.name, b.name)) || (a.seen <=> b.seen) }
        list.sort do |a, b|
          case sort
          when 'name' then by_name.call(a, b)
          when '-name' then by_name.call(b, a)
          when 'count' then nonzero(a.count <=> b.count) || by_name.call(a, b)
          else nonzero(b.count <=> a.count) || by_name.call(a, b)
          end
        end
      end

      def self.nonzero(value)
        value.zero? ? nil : value
      end

      private_class_method :discover, :bucket, :slug, :order, :nonzero
    end
  end
end
