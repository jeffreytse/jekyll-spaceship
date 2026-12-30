# frozen_string_literal: true

module Jekyll::Spaceship
  module Sitemap
    # `split: sections`: the entries in one sitemap per section, posts
    # first, then pages (pages, static files and `include:` URLs), then
    # each other collection by name: sitemap-posts.xml, sitemap-pages.xml,
    # sitemap-<collection>.xml, the name slugged (Jekyll's slugify).
    #
    # A section without entries gets no sitemap; one above Sitemap.limit
    # is numbered (sitemap-posts-1.xml, ...). Two sections that slug the
    # same get unique names, with a warning. A site file at a section's
    # sitemap is kept and the section left out, with a warning.
    class Sections
      PAGES = 'pages'
      POSTS = 'posts'

      def initialize(entries, names, logger)
        @entries = entries
        @names = names
        @logger = logger
      end

      # [[file name, entries]]
      def files
        bases = {}
        sections.flat_map do |name, entries|
          chunks = entries.each_slice(Sitemap.limit).to_a
          base = unique_base(name, chunks.size, bases)
          next numbered(base, chunks) if chunks.size > 1

          file = "#{base}.xml"
          if @names.site?(file)
            @logger.warn "the site has its own /#{file}, which is kept; the #{name} sitemap is not written"
            next []
          end
          [[@names.claim(file), entries]]
        end
      end

      private

      # [name, entries] in order: posts, pages, then the other collections
      def sections
        groups = @entries.group_by do |entry|
          item = entry.item
          item.is_a?(Jekyll::Document) ? [:collection, item.collection.label] : [:pages, PAGES]
        end
        order = [[:collection, POSTS], [:pages, PAGES]]
        keys = order.select { |key| groups.key?(key) } + (groups.keys - order)
        keys.map { |key| [key.last, groups[key]] }
      end

      def numbered(base, chunks)
        @names.numbered(base, chunks.size).zip(chunks)
      end

      # sitemap-<slug>, or sitemap-<slug>-2, ... when another section has it
      def unique_base(name, count, bases)
        base = "sitemap-#{slug(name)}"
        unique = base
        number = 1
        while bases.key?(unique) || (count == 1 && @names.claimed?("#{unique}.xml"))
          number += 1
          unique = "#{base}-#{number}"
        end
        if unique != base
          other = bases[base] ? "`#{bases[base]}`" : 'another section'
          @logger.warn "the sitemaps of #{other} and `#{name}` would share the name #{base}; `#{name}` gets #{unique}"
        end
        bases[unique] = name
        unique
      end

      def slug(name)
        slug = Jekyll::Utils.slugify(name.to_s)
        slug.empty? ? 'section' : slug
      end
    end
  end
end
