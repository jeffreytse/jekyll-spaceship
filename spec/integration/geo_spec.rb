# frozen_string_literal: true

require 'json'

RSpec.describe 'maps and 3D models in a site (geo-processor)' do
  include SiteHelpers

  after(:all) { Jekyll::Spaceship::Manager.class_variable_set(:@@_processors, []) }

  GEO_PAGE = <<~MD
    ---
    layout: default
    ---
    ```geojson
    {"type": "Point", "coordinates": [125.6, 10.1]}
    ```

    ```topojson
    {"type": "Topology", "objects": {}, "arcs": []}
    ```

    ```stl
    solid s
      facet normal 0 0 1
        outer loop
          vertex 0 0 0
          vertex 1 0 0
          vertex 0 1 0
        endloop
      endfacet
    endsolid s
    ```
  MD

  PLAIN_PAGE = "---\nlayout: default\n---\n```ruby\nputs 1\n```\n"

  it 'renders the blocks when the processor is enabled' do
    built = build_site(
      { 'index.md' => GEO_PAGE, 'plain.md' => PLAIN_PAGE },
      config: { 'jekyll-spaceship' => { 'processors' => ['geo-processor'] } }
    )
    doc = built.html('index.html')
    expect(doc.css('div.geo-map').map { |m| m['data-type'] }).to eq(%w[geojson topojson])
    expect(JSON.parse(doc.at('div.geo-map script').text)['type']).to eq('Point')
    expect(doc.at('div.stl-model script').text).to include('solid s')
    expect(doc.css('head script[src*="leaflet"]').size).to eq(1)
    expect(doc.css('head script[src*="topojson-client"]').size).to eq(1)
    expect(doc.css('head script[type="importmap"]').size).to eq(1)

    plain = built.html('plain.html')
    expect(plain.at('head link, head script')).to be_nil
    expect(plain.at('code.language-ruby, .language-ruby')).not_to be_nil
  ensure
    built&.cleanup
  end

  it 'renders the blocks on a page without a layout' do
    built = build_site(
      { 'bare.md' => GEO_PAGE.sub("layout: default\n", "") },
      config: { 'jekyll-spaceship' => { 'processors' => ['geo-processor'] } }
    )
    html = built.output('bare.html')
    expect(html).to include('class="geo-map"', 'class="stl-model"', 'data-spaceship="geo"')
    stray = Nokogiri::HTML5(html).css('.language-geojson').reject { |n| n.ancestors('noscript').any? }
    expect(stray).to be_empty
  ensure
    built&.cleanup
  end

  it 'is off with the default processors' do
    built = build_site({ 'index.md' => GEO_PAGE })
    doc = built.html('index.html')
    expect(doc.at('.geo-map, .stl-model')).to be_nil
    expect(doc.at('.language-geojson')).not_to be_nil
  ensure
    built&.cleanup
  end
end
