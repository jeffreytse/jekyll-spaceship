# frozen_string_literal: true

require 'yaml'

# README "9. Modifying Element Usage". The configs are read from the README's
# own yml blocks, so the examples are tested as written.
RSpec.describe 'Modifying element usage (README)' do
  def readme_blocks
    readme = File.read(File.expand_path('../../README.md', __dir__))
    section = readme[/^### 9\. Modifying Element Usage\n(.*?)^### 10\./m, 1]
    section.scan(/```yml\n(.*?)```/m).map { |(yaml)| YAML.safe_load(yaml)['jekyll-spaceship']['element'] }
  end

  # The nth yml block of the section: 0 comprehensive, 1 Example 1, 2 and 3
  # Example 2 and its opt-out, 4 Example 3.
  def readme_config(index)
    readme_blocks.fetch(index)
  end

  def render_with(config, markdown)
    render_page(markdown, config: { 'element-processor' => config })
  end

  def render_yaml(yaml, markdown)
    render_with(YAML.safe_load(yaml), markdown)
  end

  describe 'comprehensive example' do
    let(:html) do
      <<~HTML
        <p><a class="old" href="/o">old</a></p>
        <p><a class="link1" href="/s">one</a> <a class="link2" href="/t">two</a></p>
        <div class="box"><b>old</b></div>
        <table><tr><td>1</td></tr></table>
        <p><a class="link" href="/l">l</a></p>
        <h1 id="title">old</h1>
      HTML
    end
    let(:warnings) { logged { @doc = render_with(readme_config(0), html) } }
    let(:doc) { warnings && @doc }

    it 'is read without warnings' do
      expect(warnings).not_to match(/ElementProcessor/)
    end

    it 'replaces a.old (String Style)' do
      expect([doc.at('a.old'), doc.at('em')&.text]).to eq([nil, 'Gone'])
    end

    it 'sets props on a.link1 and a.link2 (Hash Style)' do
      links = doc.css('a.link1, a.link2')
      expect(links.map { |a| [a['title'], a['href'], a['style'], a['download']] }).to eq([
        ['Good link', '/s?a=123', 'color: red;font-size: 1.2em', ''],
        ['Good link', '/t?a=123', 'color: red;font-size: 1.2em', ''],
      ])
    end

    it 'renames div.box and adds the children after the existing ones' do
      box = doc.at('section.box')
      expect(box.children.map(&:name)).to eq(%w(b span span))
      outer = box.at('> span[prop1="1"]')
      expect([outer['prop2'], outer['prop3'], squish(outer)]).to eq(%w(2 3 JekyllYap!))
      expect(outer.at('span[prop1="a"][prop2="b"][prop3="c"] > b')&.text).to eq('Yap!')
    end

    it 'wraps tables' do
      expect(doc.at('div.table-wrapper > table')).not_to be_nil
    end

    it 'replaces a.link' do
      expect([doc.at('a.link'), doc.at('a[href="//t.com"]')&.text]).to eq([nil, 'Link'])
    end

    it 'replaces the inner html of h1#title' do
      expect(squish(doc.at('h1#title'))).to eq("I'm a title!")
    end
  end

  describe 'Example 1: external links' do
    let(:doc) do
      render_with(readme_config(1), "[external](https://example.com) [internal](/about/)\n")
    end

    it 'adds target, rel and the ext-link class to external links' do
      link = doc.at('a[href="https://example.com"]')
      expect([link['target'], link['rel'], link['class']]).to eq(['_blank', 'noopener noreferrer', 'ext-link'])
    end

    it 'leaves internal links alone' do
      link = doc.at('a[href="/about/"]')
      expect(%w(target rel class).map { |attr| link[attr] }).to eq([nil, nil, nil])
    end
  end

  describe 'Example 2: lazy loading' do
    let(:html) { %(<img src="/a.png"> <img class="eager" src="/logo.png">\n\n<iframe src="/f"></iframe>\n) }

    it 'sets loading=lazy on img and iframe tags' do
      doc = render_with(readme_config(2), html)
      expect(doc.css('img, iframe').map { |node| node['loading'] }).to eq(%w(lazy lazy lazy))
    end

    it 'loads img.eager eagerly with the opt-out rule' do
      doc = render_with(readme_config(3), html)
      expect(doc.css('img, iframe').map { |node| node['loading'] }).to eq(%w(lazy eager lazy))
    end
  end

  describe 'Example 3: scrolling tables' do
    it 'wraps tables in a scrolling div' do
      doc = render_with(readme_config(4), "<table><tr><td>1</td></tr></table>\n")
      wrapper = doc.at('table').parent
      expect([wrapper.name, wrapper['class'], wrapper['style']]).to eq(['div', 'table-scroll', 'overflow-x: auto'])
    end
  end

  describe 'children' do
    it 'adds children after the existing ones (leading empty item)' do
      doc = render_yaml(<<~YML, %(<div class="box"><b>old</b></div>\n))
        css:
          - div.box:
              children:
                -
                - "<span>new</span>"
      YML
      expect(doc.at('div.box').children.map(&:name)).to eq(%w(b span))
    end

    it 'adds children before the existing ones (trailing empty item)' do
      doc = render_yaml(<<~YML, %(<div class="box"><b>old</b></div>\n))
        css:
          - div.box:
              children:
                - "<span>new</span>"
                -
      YML
      expect(doc.at('div.box').children.map(&:name)).to eq(%w(span b))
    end

    it 'uses only the first empty item, with a warning' do
      doc = nil
      warnings = logged do
        doc = render_yaml(<<~YML, %(<div class="box"><b>old</b></div>\n))
          css:
            - div.box:
                children:
                  -
                  - "<span>new</span>"
                  -
        YML
      end
      expect([doc.at('div.box').children.map(&:name), warnings]).to match([%w(b span), /only one empty item/])
    end
  end

  describe 'boolean props' do
    it 'sets a boolean attribute for true and removes it for false' do
      doc = render_yaml(<<~YML, %(<p><input class="a"> <input class="b" disabled></p>\n))
        css:
          - input.a:
              props:
                disabled: true
          - input.b:
              props:
                disabled: false
      YML
      expect([doc.at('input.a')['disabled'], doc.at('input.b').key?('disabled')]).to eq(['', false])
    end
  end
end
