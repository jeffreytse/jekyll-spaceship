# frozen_string_literal: true

module Jekyll::Spaceship
  module Seo
    # Fills a page's <head> with the SEO elements (Tags) it is missing,
    # after what it has, and removes exact duplicates (the same element
    # with the same attributes, twice). A tag the head has, the theme's or
    # jekyll-seo-tag's, is never changed. What a tag stands for:
    #
    # - a <title>, a <meta> by its name and its property, a canonical, prev
    #   or next <link>, an alternate <link> by its hreflang, a JSON-LD
    #   <script>;
    # - an image (og:image), a video (og:video), the Twitter image and the
    #   type (og:type) with their details: a head with its own image gets
    #   none of the details of another one.
    module Head
      GROUPS = {
        'property:og:image:height' => 'property:og:image', 'property:og:image:width' => 'property:og:image',
        'property:og:image:alt' => 'property:og:image', 'name:twitter:image:alt' => 'name:twitter:image',
        'property:og:video:secure_url' => 'property:og:video', 'property:og:video:type' => 'property:og:video',
        'property:og:video:width' => 'property:og:video', 'property:og:video:height' => 'property:og:video',
        'property:article:published_time' => 'property:og:type',
        'property:article:modified_time' => 'property:og:type'
      }.freeze
      RELS = %w[canonical prev next].freeze
      JSON_LD = 'application/ld+json'

      # Whether the head changed; left_out: keys never to add; dedupe:
      # whether to remove exact duplicates
      def self.fill(head, elements, left_out = [], dedupe: true)
        removed = dedupe ? dedupe(head) : false
        existing = left_out.to_h { |key| [key, true] }
        head.element_children.each { |node| keys(node.name, node).each { |key| existing[key] = true } }
        existing['json-ld'] = true if head.document.at('script[type="application/ld+json"]')
        present = existing.dup
        added = elements.filter_map do |element|
          missing = keys(element.name, element.attributes).reject { |key| present[key] || existing[GROUPS[key]] }
          next if missing.empty?

          node = build(head.document, element, missing)
          missing.each { |key| present[key] = true }
          node
        end
        added.each { |node| head.add_child(node) }
        removed || !added.empty?
      end

      # What an element stands for (keys); attributes: a node or a Hash
      def self.keys(name, attributes)
        case name.downcase
        when 'title' then ['title']
        when 'meta'
          %w[name property].filter_map { |kind| attributes[kind] && "#{kind}:#{attributes[kind].strip.downcase}" }
        when 'link' then link_keys(attributes)
        when 'script' then attributes['type'].to_s.strip.casecmp?(JSON_LD) ? ['json-ld'] : []
        else []
        end
      end

      def self.link_keys(attributes)
        rels = attributes['rel'].to_s.downcase.split
        keys = (rels & RELS).map { |rel| "rel:#{rel}" }
        keys << "hreflang:#{attributes['hreflang'].strip.downcase}" if rels.include?('alternate') && attributes['hreflang']
        keys
      end

      # A node of the element; a <meta> with a name and a property, of
      # which only one is missing, gets that one alone
      def self.build(doc, element, missing)
        attributes = element.attributes
        if element.name == 'meta' && attributes.key?('name') && attributes.key?('property') && missing.size == 1
          kind = missing.first.start_with?('name:') ? 'name' : 'property'
          attributes = { kind => attributes[kind], 'content' => attributes['content'] }
        end
        node = doc.create_element(element.name)
        attributes.each { |key, value| node[key] = value.to_s }
        node.content = element.text if element.text
        node
      end

      # Removes the second of two <meta> or <link> elements alike
      def self.dedupe(head)
        seen = {}
        removed = false
        head.element_children.each do |node|
          next unless %w[meta link].include?(node.name)

          signature = [node.name, node.attribute_nodes.map { |a| [a.name, a.value] }.sort]
          if seen[signature]
            node.remove
            removed = true
          else
            seen[signature] = true
          end
        end
        removed
      end

      private_class_method :link_keys, :build, :dedupe
    end
  end
end
