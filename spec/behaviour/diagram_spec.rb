# frozen_string_literal: true

require 'base64'
require 'zlib'

# README "3. PlantUML Usage" and "4. Mermaid Usage".
RSpec.describe 'Diagram usage (README)' do
  # PlantUML's encoding: deflated, then base64 with its own alphabet
  def plantuml_source(img)
    data = img['src'][%r{/([0-9A-Za-z_-]+)\z}, 1]
    deflated = Base64.decode64(data.tr('0-9A-Za-z\\-_', 'A-Za-z0-9+/'))
    Zlib::Inflate.new(-Zlib::MAX_WBITS).inflate(deflated).force_encoding('UTF-8')
  end

  # mermaid.ink's pako: encoding, deflated with a zlib header
  def mermaid_payload(img)
    encoded = img['src'][%r{/pako:([\w-]+)\z}, 1]
    JSON.parse(Zlib::Inflate.inflate(Base64.urlsafe_decode64(encoded + ('=' * (-encoded.size % 4)))))
  end

  describe 'PlantUML' do
    it 'renders a ```plantuml! code block as an image' do
      doc = render_page("```plantuml!\nBob -> Alice : hello world\n```\n")
      img = doc.at('img.plantuml')
      expect(plantuml_source(img)).to eq("@startuml\nBob -> Alice : hello world\n@enduml")
    end

    it 'renders an @startuml ... @enduml block as an image' do
      doc = render_page("@startuml\nBob -> Alice : hello\n@enduml\n")
      expect(plantuml_source(doc.at('img.plantuml'))).to eq("@startuml\nBob -> Alice : hello\n@enduml")
    end

    it 'serves images from the plantuml.com server over https' do
      doc = render_page("```plantuml!\nA -> B\n```\n")
      expect(doc.at('img.plantuml')['src']).to start_with('https://www.plantuml.com/plantuml/svg/')
    end

    it 'describes the image for screen readers' do
      doc = render_page("```plantuml!\ntitle Greeting\nBob -> Alice : hello\n```\n")
      expect(doc.at('img.plantuml')['alt']).to eq('Greeting')
    end

    it 'leaves the diagram source out of the page' do
      doc = render_page("@startuml\nBob -> Alice : hello\n@enduml\n")
      expect(doc.text).not_to include('Bob -> Alice')
    end

    it 'supports a custom class, code name, markers and server' do
      config = {
        'plantuml-processor' => {
          'css' => { 'class' => 'diagram' },
          'syntax' => { 'code' => 'uml!', 'custom' => ['\[uml\]', '\[/uml\]'] },
          'src' => 'https://kroki.example/plantuml/svg/'
        }
      }
      doc = render_page("```uml!\nA -> B\n```\n\n[uml]\nC -> D\n[/uml]\n", config: config)
      expect(doc.css('img.diagram').map { |img| plantuml_source(img) })
        .to eq(["@startuml\nA -> B\n@enduml", "@startuml\nC -> D\n@enduml"])
      expect(doc.css('img.diagram').map { |img| img['src'] })
        .to all(start_with('https://kroki.example/plantuml/svg/'))
    end

    it 'inlines the svg at build time in pre-fetch mode' do
      url = 'https://www.plantuml.com/plantuml/svg/SoWkIImgAStDuN9KqBLJSE9oICrB0N81'
      stub_http(url, body: '<?xml version="1.0"?><svg width="1"></svg>', content_type: 'image/svg+xml')
      doc = render_page("```plantuml!\nA -> B\n```\n",
                        config: { 'plantuml-processor' => { 'mode' => 'pre-fetch' } })
      expect(doc.at('svg.plantuml')).not_to be_nil
    end
  end

  describe 'Mermaid' do
    let(:pie) do
      "pie title Pets adopted by volunteers\n  \"Dogs\" : 386\n  \"Cats\" : 85\n  \"Rats\" : 35\n"
    end

    it 'renders a ```mermaid! code block as an image' do
      doc = render_page("```mermaid!\n#{pie}```\n")
      expect(mermaid_payload(doc.at('img.mermaid'))['code']).to start_with('pie title Pets adopted by volunteers')
    end

    it 'renders an @startmermaid ... @endmermaid block as an image' do
      doc = render_page("@startmermaid\n#{pie}@endmermaid\n")
      expect(mermaid_payload(doc.at('img.mermaid'))['code']).to include('"Rats" : 35')
    end

    it 'serves images from mermaid.ink' do
      doc = render_page("```mermaid!\n#{pie}```\n")
      expect(doc.at('img.mermaid')['src']).to start_with('https://mermaid.ink/svg/')
    end

    it 'sends the default theme config' do
      doc = render_page("```mermaid!\n#{pie}```\n")
      expect(mermaid_payload(doc.at('img.mermaid'))['mermaid']).to eq('theme' => 'default')
    end

    it 'sends a configured theme' do
      doc = render_page("```mermaid!\n#{pie}```\n",
                        config: { 'mermaid-processor' => { 'config' => { 'theme' => 'dark' } } })
      expect(mermaid_payload(doc.at('img.mermaid'))['mermaid']).to eq('theme' => 'dark')
    end
  end
end
