# frozen_string_literal: true

module Jekyll::Spaceship
  module Sitemap
    # The XML of a sitemap and a sitemap index (sitemaps.org). Locs and
    # lastmods come escaped (Filters); hreflang values are escaped here.
    module Xml
      HEAD = %(<?xml version="1.0" encoding="UTF-8"?>\n)
      NAMESPACE = 'http://www.sitemaps.org/schemas/sitemap/0.9'
      URLSET = %(<urlset xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" ) +
               %(xsi:schemaLocation="#{NAMESPACE} #{NAMESPACE}/sitemap.xsd" xmlns="#{NAMESPACE}")
      XHTML = ' xmlns:xhtml="http://www.w3.org/1999/xhtml"'

      # stylesheet: the escaped URL of an XSL stylesheet, or nil
      def self.urlset(entries, stylesheet = nil)
        xhtml = entries.any?(&:alternates)
        out = +"#{HEAD}#{stylesheet_tag(stylesheet)}#{URLSET}#{xhtml ? XHTML : ''}>\n"
        entries.each do |entry|
          out << "<url>\n<loc>#{entry.loc}</loc>\n"
          out << "<lastmod>#{entry.lastmod}</lastmod>\n" if entry.lastmod
          Array(entry.alternates).each do |lang, href|
            out << %(<xhtml:link rel="alternate" hreflang="#{escape(lang)}" href="#{href}"/>\n)
          end
          out << "</url>\n"
        end
        out << "</urlset>\n"
      end

      # sitemaps: [escaped loc, lastmod or nil]
      def self.index(sitemaps, stylesheet = nil)
        out = +"#{HEAD}#{stylesheet_tag(stylesheet)}<sitemapindex xmlns=\"#{NAMESPACE}\">\n"
        sitemaps.each do |loc, lastmod|
          out << "<sitemap>\n<loc>#{loc}</loc>\n"
          out << "<lastmod>#{lastmod}</lastmod>\n" if lastmod
          out << "</sitemap>\n"
        end
        out << "</sitemapindex>\n"
      end

      def self.stylesheet_tag(href)
        href ? %(<?xml-stylesheet type="text/xsl" href="#{href}"?>\n) : ''
      end

      def self.escape(text)
        text.to_s.encode(xml: :attr)[1..-2]
      end

      private_class_method :stylesheet_tag
    end
  end
end
