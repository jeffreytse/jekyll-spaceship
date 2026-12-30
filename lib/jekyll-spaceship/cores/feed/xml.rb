# frozen_string_literal: true

module Jekyll::Spaceship
  module Feed
    # The Atom XML of a feed, element for element as jekyll-feed's
    # template writes it (minified the same way). Values come escaped
    # (Entry, Filters).
    #
    # head: { stylesheet, lang, self, alternate, updated, id, title,
    # subtitle, icon, logo, author, links }; links are archive links
    # (RFC 5005) as [rel, escaped href]; entries: [Entry, content or nil].
    module Xml
      ATOM = 'http://www.w3.org/2005/Atom'
      MEDIA = 'http://search.yahoo.com/mrss/'
      HISTORY = 'http://purl.org/syndication/history/1.0'

      def self.feed(head, entries)
        out = +%(<?xml version="1.0" encoding="utf-8"?>)
        out << %(<?xml-stylesheet type="text/xml" href="#{head[:stylesheet]}"?>) if head[:stylesheet]
        out << %(<feed xmlns="#{ATOM}" #{lang(head[:lang])})
        out << %( xmlns:fh="#{HISTORY}") if head[:archive]
        out << '>'
        out << %(<generator uri="https://jekyllrb.com/" version="#{Jekyll::VERSION}">Jekyll</generator>)
        out << %(<link href="#{head[:self]}" rel="self" type="application/atom+xml" />)
        hreflang = head[:lang] ? %(hreflang="#{head[:lang]}" ) : ''
        out << %(<link href="#{head[:alternate]}" rel="alternate" type="text/html" #{hreflang}/>)
        head[:links].each { |rel, href| out << %(<link href="#{href}" rel="#{rel}" type="application/atom+xml" />) }
        out << '<fh:archive />' if head[:archive]
        out << "<updated>#{head[:updated]}</updated><id>#{head[:id]}</id>"
        out << %(<title type="html">#{head[:title]}</title>) if head[:title]
        out << "<subtitle>#{head[:subtitle]}</subtitle>" if head[:subtitle]
        out << "<icon>#{head[:icon]}</icon>" if head[:icon]
        out << "<logo>#{head[:logo]}</logo>" if head[:logo]
        out << author(head[:author]) if head[:author]
        entries.each { |entry, content| out << entry(entry, content) }
        out << '</feed>'
      end

      def self.lang(value)
        value ? %(xml:lang="#{value}") : ''
      end

      def self.entry(entry, content)
        out = +"<entry#{entry.lang ? " xml:lang=\"#{entry.lang}\"" : ''}>"
        out << %(<title type="html">#{entry.title}</title>)
        out << %(<link href="#{entry.link}" rel="alternate" type="text/html" title="#{entry.title}" />)
        out << "<published>#{entry.published}</published><updated>#{entry.updated}</updated><id>#{entry.id}</id>"
        if content
          out << %(<content type="html" xml:base="#{entry.link}"><![CDATA[#{content}]]></content>)
        end
        out << author(entry.author || ['', nil, nil])
        entry.categories.each { |term| out << %(<category term="#{term}" />) }
        out << %(<summary type="html"><![CDATA[#{entry.summary}]]></summary>) if entry.summary
        if entry.image
          out << %(<media:thumbnail xmlns:media="#{MEDIA}" url="#{entry.image}" />)
          out << %(<media:content medium="image" url="#{entry.image}" xmlns:media="#{MEDIA}" />)
        end
        out << '</entry>'
      end

      # name, email, uri (escaped)
      def self.author(values)
        name, email, uri = values
        out = +"<author><name>#{name}</name>"
        out << "<email>#{email}</email>" if email
        out << "<uri>#{uri}</uri>" if uri
        out << '</author>'
      end

      private_class_method :lang, :entry, :author
    end
  end
end
