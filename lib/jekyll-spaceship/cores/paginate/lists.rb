# frozen_string_literal: true

require 'digest'

module Jekyll::Spaceship
  module Paginate
    # Lists and series navigation: with `lists:`, each item of a
    # paginated list, and of each of its groups, gets its place in that
    # list under `lists` in its data (`page.lists` in Liquid), keyed by the
    # list's name:
    #
    #   { name, title, url, index, total, previous, next, first, last }
    #
    # `url` is the list's first page, `index` the item's place from 1,
    # `total` the list's size, and the items before and after it are
    # `{ title, url }` (or nil), in the list's order. An item keeps its own `lists:` front
    # matter, with a warning.
    #
    # The places are given before the site renders, so any page can read
    # them, and taken back before the next build (jekyll serve), so an item
    # that leaves a list has no place in it.
    module Lists
      KEY = 'lists'

      # Before each build: take back the places given in the last one
      def self.reset
        (@given || {}).each { |item, lists| item.data.delete(KEY) if item.data[KEY].equal?(lists) }
        @given = {}.compare_by_identity
        @own = {}.compare_by_identity
        @names = {}
      end

      # name: the list's name; title: its title; url: its first page;
      # items: in the list's order; source: the page declaring it
      def self.add(name, title, url, items, source)
        reset if @given.nil?
        if (other = @names[name])
          logger.warn "#{source}: list name `#{name}` is also #{other}'s; that list keeps it, so set another name " \
                      'with lists: <name>'
          return
        end
        @names[name] = source
        links = items.map { |item| { 'title' => item.data['title'], 'url' => item.url } }
        items.each_with_index do |item, index|
          lists = lists_of(item, source)
          next if lists.nil?

          lists[name] = {
            'name' => name, 'title' => title, 'url' => url, 'index' => index + 1, 'total' => items.size,
            'previous' => index.positive? ? links[index - 1] : nil, 'next' => links[index + 1],
            'first' => links.first, 'last' => links.last
          }
        end
      end

      # The build cache: an item's output depends on its places
      def self.cache_key(item)
        lists = @given && @given[item]
        lists && "lists:#{Digest::SHA256.hexdigest(lists.inspect)}"
      end

      def self.lists_of(item, source)
        return @given[item] if @given.key?(item)
        return nil if @own.key?(item)

        if item.data.key?(KEY)
          @own[item] = true
          path = item.respond_to?(:relative_path) ? item.relative_path : item.url
          logger.warn "#{path}: its own `#{KEY}:` front matter is kept, so it has no place in the lists of #{source}"
          return nil
        end
        @given[item] = item.data[KEY] = {}
      end

      def self.logger
        @logger ||= Logger.new('PaginateProcessor')
      end

      private_class_method :lists_of, :logger
    end
  end
end
