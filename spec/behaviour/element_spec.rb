# frozen_string_literal: true

require 'yaml'

# README "9. Modifying Element Usage". Configs are the README YAML.
RSpec.describe 'Modifying element usage (README)' do
  def render_with(yaml, markdown)
    config = { 'element-processor' => YAML.safe_load(yaml) }
    render_page(markdown, config: config)
  end

  describe 'comprehensive example' do
    let(:yaml) do
      <<~YML
        css:
          - a: '<h1>Test</h1>'
          - ['a.link1', 'a.link2']:
              name: img
              props:
                title: Good image
                src: ['(^.*$)', '\\0?a=123']
                style:
                  color: red
                  font-size: '1.2em'
          - a.link: '<a href="//t.com">Link</a>'
          - 'h1#title':
              children: I'm a title!
      YML
    end

    it 'replaces all a tags (String Style)' do
      doc = render_with(yaml, "[plain](/x)\n")
      expect([doc.at('a'), squish(doc.at('h1'))]).to eq([nil, 'Test'])
    end

    it 'replaces the inner html of h1#title' do
      doc = render_with(yaml, "<h1 id=\"title\">old</h1>\n")
      expect(squish(doc.at('h1#title'))).to eq("I'm a title!")
    end
  end

  describe 'Hash Style rule' do
    let(:doc) do
      render_with(<<~YML, %(<p><a class="link1" src="/s">one</a> <a class="link2" src="/t">two</a></p>\n))
        css:
          - ['a.link1', 'a.link2']:
              name: img
              props:
                title: Good image
                src: ['(^.*$)', '\\0?a=123']
                style:
                  color: red
                  font-size: '1.2em'
      YML
    end

    it 'applies to every selector in the list and renames the tag' do
      expect(doc.css('img').map { |img| img['class'] }).to eq(%w(link1 link2))
    end

    it 'adds a plain attribute' do
      expect(doc.css('img').map { |img| img['title'] }.uniq).to eq(['Good image'])
    end

    it 'rewrites an attribute with a regex pattern' do
      expect(doc.css('img').map { |img| img['src'] }).to eq(['/s?a=123', '/t?a=123'])
    end

    it 'builds a style attribute from a hash' do
      expect(doc.at('img')['style']).to eq('color: red;font-size: 1.2em')
    end
  end

  describe 'children' do
    it 'adds children after the existing ones (leading empty item)' do
      doc = render_with(<<~YML, %(<div class="box"><b>old</b></div>\n))
        css:
          - div.box:
              children:
                -
                - "<span>new</span>"
      YML
      expect(doc.at('div.box').children.map(&:name)).to eq(%w(b span))
    end

    it 'builds nested children from hashes' do
      doc = render_with(<<~YML, %(<div class="box"></div>\n))
        css:
          - div.box:
              children:
                - name: span
                  props:
                    prop1: "1"
                  children:
                    - "<span>Jekyll</span>"
                    - name: span
                      props:
                        prop1: "a"
                      children: "<b>Yap!</b>"
      YML
      outer = doc.at('div.box > span[prop1="1"]')
      expect([squish(outer), outer.at('span[prop1="a"] > b')&.text]).to eq(['JekyllYap!', 'Yap!'])
    end
  end

  describe 'Example 1: external links' do
    let(:doc) do
      render_with(<<~YML, "[external](https://example.com)\n")
        css:
          - a:
              props:
                class: ['(^.*$)', '\\0 ext-link']
                target: _blank
                rel: noopener noreferrer
      YML
    end

    it 'adds target and rel' do
      link = doc.at('a')
      expect([link['target'], link['rel']]).to eq(['_blank', 'noopener noreferrer'])
    end

    it 'adds the ext-link class' do
      expect(doc.at('a')['class'].split).to eq(['ext-link'])
    end
  end

  describe 'Example 2: lazy loading' do
    it 'sets the loading attribute' do
      doc = render_with(<<~YML, "![img](/a.png)\n")
        css:
          - img:
              props:
                loading: lazy
      YML
      expect(doc.at('img')['loading']).to eq('lazy')
    end
  end
end
