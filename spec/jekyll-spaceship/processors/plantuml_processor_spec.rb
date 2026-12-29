# frozen_string_literal: true

RSpec.describe Jekyll::Spaceship::PlantumlProcessor do
  # build_processor writes overrides into the shared Config store; start
  # every example from the defaults.
  before { Jekyll::Spaceship::Config.class_variable_get(:@@store).delete('plantuml-processor') }

  def plantuml(config = {})
    build_processor(described_class, config)
  end

  def render(markdown, config = {})
    process_markdown(plantuml(config), markdown)
  end

  def img(markdown, config = {})
    Nokogiri::HTML5.fragment(render(markdown, config)).at('img')
  end

  # The diagram source encoded in a default plantuml url.
  def decoded(url)
    [url[/~h(\h+)\z/, 1]].pack('H*')
  end

  describe 'default config' do
    it 'renders through the plantuml server over https' do
      expect(described_class.config['src']).to eq('https://www.plantuml.com/plantuml/svg/')
    end
  end

  describe 'code block syntax' do
    let(:markdown) { "```plantuml!\nBob -> Alice : hello\n```\n" }

    it 'replaces the block with an image' do
      expect(img(markdown)).not_to be_nil
    end

    it 'points the image at the plantuml server' do
      expect(img(markdown)['src']).to start_with('https://www.plantuml.com/plantuml/svg/~h')
    end

    it 'encodes the diagram wrapped in @startuml/@enduml' do
      expect(decoded(img(markdown)['src'])).to eq("@startuml\nBob -> Alice : hello\n@enduml")
    end

    it 'accepts longer fences' do
      expect(img("````plantuml!\nA -> B\n````\n")).not_to be_nil
    end

    it 'leaves other code blocks alone' do
      expect(render("```ruby\nputs 1\n```\n")).to eq("```ruby\nputs 1\n```\n")
    end
  end

  describe 'custom syntax' do
    it 'replaces @startuml ... @enduml with an image' do
      expect(decoded(img("@startuml\nA -> B\n@enduml\n")['src'])).to eq("@startuml\nA -> B\n@enduml")
    end

    it 'keeps escaped markers as plain text' do
      expect(render("\\@startuml\nA\n\\@enduml\n")).to eq("@startuml\nA\n@enduml\n")
    end

    it 'supports custom markers' do
      config = { 'syntax' => { 'custom' => ['%%begin', '%%end'] } }
      expect(img("%%begin\nA -> B\n%%end\n", config)).not_to be_nil
    end
  end

  describe 'config' do
    it 'uses the configured css class' do
      expect(img("@startuml\nA\n@enduml", 'css' => { 'class' => 'uml' })['class']).to eq('uml')
    end

    it 'uses the plantuml css class by default' do
      expect(img("@startuml\nA\n@enduml")['class']).to eq('plantuml')
    end

    it 'appends the hex code to a custom server' do
      url = plantuml('src' => 'https://k/svg/').get_url('A')
      expect(url).to eq('https://k/svg/~h41')
    end

    it 'fills a {hexcode} placeholder' do
      expect(plantuml('src' => 'https://k/{hexcode}.svg').get_url('A')).to eq('https://k/~h41.svg')
    end

    it 'rejects unsupported placeholders' do
      expect { plantuml('src' => 'https://k/{other}').get_url('A') }
        .to raise_error(/No supported src/)
    end
  end

  describe 'pre-fetch mode' do
    let(:markdown) { "@startuml\nA\n@enduml" }
    let(:url) { plantuml.get_url("@startuml\nA\n@enduml") }

    it 'inlines the fetched svg' do
      stub_http(url, body: '<svg width="1"></svg>', content_type: 'image/svg+xml')
      expect(render(markdown, 'mode' => 'pre-fetch')).to eq('<svg class="plantuml" width="1"></svg>')
    end

    it 'falls back to the image url when fetching fails' do
      stub_http(url, body: 'down', status: 500)
      html = nil
      expect(logged { html = render(markdown, 'mode' => 'pre-fetch') }).to match(/down/)
      expect(Nokogiri::HTML5.fragment(html).at('img')['src']).to eq(url)
    end
  end

  describe 'handled flag' do
    it 'is set when a diagram was rendered' do
      processor = plantuml
      process_markdown(processor, "@startuml\nA\n@enduml")
      expect(processor.handled).to be true
    end

    it 'is not set without diagrams' do
      processor = plantuml
      process_markdown(processor, 'text')
      expect(processor.handled).to be_falsey
    end
  end

  describe 'skip check' do
    it 'needs a diagram marker in markdown' do
      expect(["```plantuml!\nA\n```", "@startuml\nA", 'plain'].map { |m| plantuml.markdown_may_apply?(m) })
        .to eq([true, true, false])
    end

    it 'always applies when a marker uses regexp syntax' do
      expect(plantuml('syntax' => { 'code' => 'plantuml.?' }).markdown_may_apply?('plain')).to be true
    end
  end
end
