# frozen_string_literal: true

require 'nokogiri'

module Jekyll::Spaceship
  # Single entry point for parsing and serializing HTML.
  #
  # Uses the HTML5 (gumbo) parser when available, which keeps SVG/MathML
  # attribute case, void elements and custom elements intact. Falls back
  # to the legacy HTML4 parser on platforms without gumbo (e.g. JRuby or
  # nokogiri < 1.12).
  module Html
    HTML5 = Nokogiri.respond_to?(:uses_gumbo?) && Nokogiri.uses_gumbo?

    DOCUMENT_PATTERN = /\A(?:\uFEFF)?\s*(?:<!--.*?-->\s*)*<(?:!doctype|html[\s>])/im.freeze

    def self.html5?
      HTML5
    end

    # Whether the content is a full HTML document rather than a fragment,
    # e.g. a page rendered without layout.
    def self.document?(content)
      DOCUMENT_PATTERN.match?(content.to_s)
    end

    # Returns a Nokogiri document for full pages and a document fragment
    # for everything else, so that fragments are not wrapped into
    # <html><body> when serialized again.
    def self.parse(content)
      content = content.to_s
      if document?(content)
        HTML5 ? Nokogiri::HTML5(content) : Nokogiri::HTML(content)
      else
        fragment(content)
      end
    end

    def self.fragment(content)
      HTML5 ? Nokogiri::HTML5.fragment(content.to_s) : Nokogiri::HTML.fragment(content.to_s)
    end

    # Parse html in the context of the document owning the given node, so
    # the new nodes can be inserted into it.
    def self.fragment_for(node, content)
      node.document.fragment(content.to_s)
    end

    # The node holding the page content: <body> for documents, the
    # fragment itself otherwise.
    def self.body(doc)
      doc.at('body') || (doc.is_a?(Nokogiri::XML::DocumentFragment) ? doc : nil)
    end

    VOID_ELEMENTS = %w(area base br col embed hr img input link meta param
                       source track wbr).freeze
    # a void element's start tag as serialized: attribute values are
    # always double-quoted, with no " inside them
    VOID_TAG = /<(#{VOID_ELEMENTS.join('|')})((?:\s+[^\s"'>\/=]+(?:="[^"]*")?)*)>/.freeze
    # raw text, where a tag is text, not an element
    RAW_TEXT = %r{(<(script|style)\b[^>]*>.*?</\2>)}mi.freeze

    # Serialize, closing void elements as Kramdown writes them (<img />),
    # so a page the plugin changed keeps the style of the rest of the
    # site, and tools expecting XHTML-style tags can still read it
    def self.serialize(doc)
      html = doc.to_html
      return html unless html.include?('<')

      html.split(RAW_TEXT).each_slice(3).map do |text, raw, _name|
        "#{text.gsub(VOID_TAG, '<\\1\\2 />')}#{raw}"
      end.join
    end
  end
end
