# frozen_string_literal: true

RSpec.describe Jekyll::Spaceship::Html do
  describe '.document?' do
    it 'detects a doctype' do
      expect(described_class.document?("<!DOCTYPE html>\n<html></html>")).to be true
    end

    it 'detects a lowercase doctype' do
      expect(described_class.document?('<!doctype html><p>x</p>')).to be true
    end

    it 'detects an html root without doctype' do
      expect(described_class.document?('<html lang="en"><body></body></html>')).to be true
    end

    it 'allows leading whitespace, comments and a BOM' do
      expect(described_class.document?("﻿  <!-- c -->\n<!DOCTYPE html>")).to be true
    end

    it 'treats layoutless output as a fragment' do
      expect(described_class.document?("<p>Hello</p>\n")).to be false
    end

    it 'does not mistake an <html-like> custom element for a document' do
      expect(described_class.document?('<htmlx>x</htmlx>')).to be false
    end

    it 'handles nil' do
      expect(described_class.document?(nil)).to be false
    end
  end

  describe '.parse' do
    it 'returns a document for full pages' do
      expect(described_class.parse('<!DOCTYPE html><p>x</p>')).to be_a(Nokogiri::XML::Document)
    end

    it 'returns a fragment for partial html' do
      expect(described_class.parse('<p>x</p>')).to be_a(Nokogiri::XML::DocumentFragment)
    end
  end

  describe '.serialize' do
    it 'round-trips a fragment without wrapping it' do
      html = "<div class=\"a\">x</div>\n<p>y</p>"
      expect(described_class.serialize(described_class.parse(html))).to eq(html)
    end

    it 'keeps UTF-8 characters' do
      html = '<p>é 😄</p>'
      expect(described_class.serialize(described_class.parse(html))).to eq(html)
    end

    it 'does not inject a meta http-equiv tag' do
      doc = described_class.parse('<!DOCTYPE html><html><head></head><body></body></html>')
      expect(described_class.serialize(doc)).not_to include('http-equiv')
    end

    context 'with the HTML5 parser', if: described_class.html5? do
      it 'keeps the case of SVG attributes and elements' do
        html = '<svg viewBox="0 0 1 1"><foreignObject></foreignObject></svg>'
        expect(described_class.serialize(described_class.parse(html))).to eq(html)
      end

      it 'gives void elements no end tags' do
        html = '<picture><source srcset="a.webp"><img src="a.png"></picture>'
        expect(described_class.serialize(described_class.parse(html)))
          .to eq('<picture><source srcset="a.webp" /><img src="a.png" /></picture>')
      end
    end
  end

  describe '.body' do
    it 'returns <body> for documents' do
      doc = described_class.parse('<!DOCTYPE html><body><p>x</p></body>')
      expect(described_class.body(doc).name).to eq('body')
    end

    it 'returns the fragment itself for fragments' do
      fragment = described_class.parse('<p>x</p>')
      expect(described_class.body(fragment)).to equal(fragment)
    end
  end

  describe '.fragment_for' do
    it 'creates nodes that can be inserted into the given document' do
      doc = described_class.parse('<!DOCTYPE html><body><p id="a">x</p></body>')
      node = doc.at('#a')
      node.replace(described_class.fragment_for(node, '<span>y</span>'))
      expect(doc.at('body').inner_html).to eq('<span>y</span>')
    end
  end

  # #69: re-serializing a page dropped the slash of <img />, which
  # Kramdown writes and XHTML-minded tools expect
  describe '.serialize' do
    def round_trip(html)
      described_class.serialize(described_class.parse(html))
    end

    it 'closes void elements the way Kramdown does' do
      expect(round_trip('<p><img src="a.png"/> a<br>b</p><hr>'))
        .to eq('<p><img src="a.png" /> a<br />b</p><hr />')
    end

    it 'closes void elements with quotes and slashes in attributes' do
      expect(round_trip('<img alt="a > b \'c\'" src="/x/y.png">'))
        .to eq('<img alt="a &gt; b \'c\'" src="/x/y.png" />')
    end

    it 'leaves tags written inside script and style alone' do
      html = '<script>let s = "<br>";</script><style>a::after{content:"<hr>"}</style>'
      expect(round_trip(html)).to eq(html)
    end

    it 'leaves non-void elements alone' do
      expect(round_trip('<p><span></span><svg><path d="M0"></path></svg></p>'))
        .to eq('<p><span></span><svg><path d="M0"></path></svg></p>')
    end

    it 'closes void elements in full documents' do
      html = round_trip("<!DOCTYPE html><html><head><meta charset=\"utf-8\"></head><body><img src=\"a\"></body></html>")
      expect(html).to include('<meta charset="utf-8" />', '<img src="a" />')
    end
  end
end
