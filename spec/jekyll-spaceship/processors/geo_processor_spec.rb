# frozen_string_literal: true

require 'json'

RSpec.describe Jekyll::Spaceship::GeoProcessor do
  before(:all) { Jekyll::Spaceship::Register.use('geo-processor') }

  GEO_POINT = '{"type": "Feature", "properties": {"name": "Dinagat"}, ' \
          '"geometry": {"type": "Point", "coordinates": [125.6, 10.1]}}'

  GEO_TOPO = '{"type": "Topology", "objects": {"example": {"type": "GeometryCollection", ' \
         '"geometries": [{"type": "Point", "coordinates": [0, 0]}]}}, "arcs": []}'

  GEO_CUBE = <<~STL
    solid cube
      facet normal 0 0 1
        outer loop
          vertex 0 0 1
          vertex 1 0 1
          vertex 0 1 1
        endloop
      endfacet
    endsolid cube
  STL

  def geo(config = {})
    build_processor(described_class, config)
  end

  # a fenced block as kramdown writes it without and with Rouge
  def block(lang, code)
    "<pre><code class=\"language-#{lang}\">#{CGI.escapeHTML(code)}\n</code></pre>"
  end

  def rouge_block(lang, code)
    "<div class=\"language-#{lang} highlighter-rouge\"><div class=\"highlight\">" \
      "<pre class=\"highlight\"><code>#{CGI.escapeHTML(code)}\n</code></pre></div></div>"
  end

  def render(body, config = {})
    process_html(geo(config), body)
  end

  def data(node)
    JSON.parse(node.at('script[type="application/json"]').text)
  end

  describe 'default config' do
    it 'is not one of the default processors' do
      expect(Jekyll::Spaceship::Config::DEFAULT_CONFIG['processors']).not_to include('geo-processor')
    end

    it 'loads pinned library versions' do
      config = described_class.config
      expect(config['leaflet']['css']).to include('leaflet@1.9.4/dist/leaflet.css')
      expect(config['leaflet']['js']).to include('leaflet@1.9.4/dist/leaflet.js')
      expect(config['topojson']).to include('topojson-client@3.1.0')
      expect(config['three']).to include('three@0.188.0')
      expect(config['height']).to eq('400px')
    end
  end

  describe 'geojson' do
    it 'turns a block into a map holding the data' do
      doc = render(block('geojson', GEO_POINT))
      map = doc.at('div.geo-map')
      expect(map['data-type']).to eq('geojson')
      expect(data(map)).to eq(JSON.parse(GEO_POINT))
      expect(doc.at('body > pre')).to be_nil
    end

    it 'keeps the source as a fallback' do
      map = render(block('geojson', GEO_POINT)).at('div.geo-map')
      expect(map.at('noscript pre code.language-geojson').text).to include('"Dinagat"')
    end

    it 'handles blocks highlighted by Rouge' do
      doc = render(rouge_block('geojson', GEO_POINT))
      expect(data(doc.at('div.geo-map'))).to eq(JSON.parse(GEO_POINT))
      expect(doc.at('div.geo-map noscript div.language-geojson')).not_to be_nil
      expect(doc.css('div.geo-map').size).to eq(1)
    end

    it 'escapes the data so it cannot close the script' do
      json = '{"type": "Feature", "properties": {"x": "</script><b>"}, "geometry": null}'
      doc = render(block('geojson', json))
      expect(data(doc.at('div.geo-map'))).to eq(JSON.parse(json))
      expect(doc.at('b')).to be_nil
      expect(doc.at('div.geo-map script').inner_html).not_to include('</')
    end

    it 'leaves invalid JSON as code and warns' do
      log = logged { @doc = render(block('geojson', '{"type": ')) }
      expect(@doc.at('div.geo-map')).to be_nil
      expect(@doc.at('pre code.language-geojson')).not_to be_nil
      expect(log).to match(/GeoProcessor.*invalid geojson/i)
    end

    it 'adds Leaflet and the init script once per page' do
      doc = render(block('geojson', GEO_POINT) + block('geojson', GEO_POINT))
      expect(doc.css('div.geo-map').size).to eq(2)
      expect(doc.css('head link[href*="leaflet.css"]').size).to eq(1)
      expect(doc.css('head script[src*="leaflet.js"]').size).to eq(1)
      expect(doc.css('head script[data-spaceship="geo-map"]').size).to eq(1)
      expect(doc.css('head style[data-spaceship="geo"]').size).to eq(1)
      expect(doc.at('script[src*="topojson"]')).to be_nil
      expect(doc.at('script[type="importmap"]')).to be_nil
    end

    it 'passes tiles and attribution to the init script' do
      doc = render(block('geojson', GEO_POINT),
                   'tiles' => 'https://t.example/{z}/{x}/{y}.png', 'attribution' => 'Example')
      init = doc.at('script[data-spaceship="geo-map"]').text
      expect(init).to include('https://t.example/{z}/{x}/{y}.png').and include('Example')
    end

    it 'uses the configured urls and height' do
      doc = render(block('geojson', GEO_POINT),
                   'leaflet' => { 'css' => '/l.css', 'js' => '/l.js' }, 'height' => '20em')
      expect(doc.at('link[href="/l.css"]')).not_to be_nil
      expect(doc.at('script[src="/l.js"]')).not_to be_nil
      expect(doc.at('style[data-spaceship="geo"]').text).to include('height:20em')
    end

    it 'adds nothing when the page has no such block' do
      processor = geo
      html = html_page(block('json', GEO_POINT))
      expect(processor.html_may_apply?(html)).to be(false)
      expect(processor.on_handle_html(html)).to eq(html)
    end
  end

  describe 'topojson' do
    it 'turns a block into a topojson map and loads topojson-client' do
      doc = render(block('topojson', GEO_TOPO))
      map = doc.at('div.geo-map')
      expect(map['data-type']).to eq('topojson')
      expect(data(map)['type']).to eq('Topology')
      expect(doc.css('head script[src*="topojson-client"]').size).to eq(1)
    end
  end

  describe 'stl' do
    it 'turns an ASCII STL block into a model holding the data' do
      doc = render(block('stl', GEO_CUBE))
      model = doc.at('div.stl-model')
      expect(data(model)).to eq(GEO_CUBE.strip)
      expect(model.at('noscript code.language-stl')).not_to be_nil
    end

    it 'adds an import map for three.js and the module init script' do
      doc = render(block('stl', GEO_CUBE) + block('stl', GEO_CUBE), 'three' => 'https://cdn.example/three@1/')
      map = JSON.parse(doc.at('head script[type="importmap"]').text)
      expect(map['imports']).to eq(
        'three' => 'https://cdn.example/three@1/build/three.module.js',
        'three/addons/' => 'https://cdn.example/three@1/examples/jsm/'
      )
      expect(doc.css('head script[type="module"][data-spaceship="stl-model"]').size).to eq(1)
      expect(doc.at('script[src*="leaflet"]')).to be_nil
    end

    it 'leaves text that is not ASCII STL and warns' do
      log = logged { @doc = render(block('stl', 'hello')) }
      expect(@doc.at('div.stl-model')).to be_nil
      expect(log).to match(/invalid stl/i)
    end
  end

  it 'leaves other code blocks alone' do
    doc = render(block('ruby', 'puts 1'))
    expect(doc.at('pre code.language-ruby')).not_to be_nil
    expect(doc.at('head link')).to be_nil
  end
end
