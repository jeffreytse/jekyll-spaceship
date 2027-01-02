# frozen_string_literal: true

require 'nokogiri'

RSpec.describe Jekyll::Spaceship::Artwork::Templates do
  let(:settings) { Jekyll::Spaceship::ArtworkProcessor.prepare_config(Jekyll::Spaceship::ArtworkProcessor.config) }

  def variables(name, title, look = {}, **data)
    spec = settings['artworks'][name]
    described_class.variables(title, spec, look, site: { 'title' => 'My <blog>', 'description' => 'Notes' },
                                                 date: Time.utc(2024, 3, 9), author: 'Ann', tags: ['a&b'], **data)
  end

  def render(name, title, style = 'aurora')
    svg = described_class.render(described_class.builtin(name, style), variables(name, title))
    Nokogiri::XML(svg) { |config| config.strict }
  end

  def size(doc)
    root = doc.root
    [root['width'], root['height'], root['viewBox']]
  end

  describe 'the card' do
    it 'is valid SVG of 1200x630 with the title, site name and date, escaped' do
      doc = render('card', 'Hello <World> & "friends"')
      expect(doc.root.name).to eq('svg')
      expect(size(doc)).to eq(['1200', '630', '0 0 1200 630'])
      text = doc.css('text').map { |node| node.text.split.join(' ') }.join("\n")
      expect(text).to include('Hello <World> & "friends"', 'My <blog>', 'Mar 9, 2024')
    end

    it 'wraps a CJK title over lines' do
      doc = render('card', '使用 Jekyll 构建个人博客的完整指南：从零开始搭建、配置主题、写作与部署的全过程')
      lines = doc.css('text tspan').map(&:text)
      expect(lines.size).to be_between(2, 3)
      expect(lines.last).to end_with('…')
    end

    it 'leaves out the site name and date unless shown' do
      spec = settings['artworks']['card'].merge('show' => [])
      svg = described_class.render(described_class.builtin('card'),
                                   described_class.variables('Hi', spec, {}, site: { 'title' => 'My blog' },
                                                                             date: Time.utc(2024, 3, 9)))
      expect(svg).not_to include('My blog', '2024')
    end
  end

  it 'makes the background valid SVG of 1920x1080 without text' do
    doc = render('background', 'Hello')
    expect(size(doc)).to eq(['1920', '1080', '0 0 1920 1080'])
    expect(doc.css('text')).to be_empty
  end

  it 'makes the thumbnail valid SVG of 400x400 with the initials' do
    doc = render('thumbnail', 'hello world')
    expect(size(doc)).to eq(['400', '400', '0 0 400 400'])
    expect(doc.css('text').map(&:text)).to eq(['HW'])
  end

  it 'gives a custom template every variable, escaped' do
    source = '<svg>{{ title }}|{{ lines | size }}|{{ initials }}|{{ site.title }}|{{ date | date: "%Y" }}|' \
             '{{ author }}|{{ tags | join: "," }}|{{ width }}x{{ height }}|{{ palette.accent }}|{{ seed.color }}</svg>'
    svg = described_class.render(source, variables('card', 'A <b>'))
    seed = Jekyll::Spaceship::Artwork::Seed.for('A <b>')['color']
    expect(svg).to eq("<svg>A &lt;b&gt;|1|AB|My &lt;blog&gt;|2024|Ann|a&amp;b|1200x630|#38bdf8|#{seed}</svg>")
  end

  it 'renders Liquid, never Ruby' do
    expect(described_class.render('<svg>{{ title }}#{1 + 1}</svg>', { 'title' => 'x' })).to eq('<svg>x#{1 + 1}</svg>')
  end
end
