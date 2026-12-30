# frozen_string_literal: true

module Jekyll::Spaceship
  module Paginate
    # Filters items by their front matter, as jekyll-paginate-v2 does:
    # `category`, `tag` and `locale` need every value listed. Other
    # filters are in the `paginate:` config's Where.
    module Filter
      # option => the front matter field it reads
      FIELDS = {
        'category' => 'categories',
        'tag' => 'tags',
        'locale' => 'locale'
      }.freeze

      def self.apply(items, options)
        wanted = FIELDS.to_h { |name, field| [field, wanted(name, options[name])] }.reject { |_, words| words.empty? }
        return items.dup if wanted.empty?

        items.select do |item|
          wanted.all? { |field, words| (words - words(item.data[field], /[;,\s]/)).empty? }
        end
      end

      def self.wanted(name, value)
        list = words(value)
        name == 'category' ? list - ['posts'] : list # every post, as jekyll-paginate-v2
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

      private_class_method :wanted
    end
  end
end
