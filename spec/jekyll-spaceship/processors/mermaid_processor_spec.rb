# frozen_string_literal: true

RSpec.describe Jekyll::Spaceship::MermaidProcessor do
  # build_processor writes overrides into the shared Config store; start
  # every example from the defaults.
  before { Jekyll::Spaceship::Config.class_variable_get(:@@store).delete('mermaid-processor') }

  def mermaid(config = {})
    build_processor(described_class, config)
  end

  def render(markdown, config = {})
    process_markdown(mermaid(config), markdown)
  end

  def img(markdown, config = {})
    Nokogiri::HTML5.fragment(render(markdown, config)).at('img')
  end

  # The JSON payload encoded in a default mermaid.ink url.
  def payload(url)
    JSON.parse(Base64.urlsafe_decode64(url.sub('https://mermaid.ink/svg/', '')))
  end

  describe 'default config' do
    it 'renders through mermaid.ink' do
      expect(described_class.config['src']).to eq('https://mermaid.ink/svg/')
    end

    it 'uses string keys for the mermaid config' do
      expect(described_class.config['config']).to eq('theme' => 'default')
    end
  end

  describe 'code block syntax' do
    let(:markdown) { "```mermaid!\ngraph TD; A-->B\n```\n" }

    it 'replaces the block with an image' do
      expect(img(markdown)).not_to be_nil
    end

    it 'encodes the diagram code in the url' do
      expect(payload(img(markdown)['src'])['code']).to eq('graph TD; A-->B')
    end

    it 'passes the mermaid config in the url' do
      expect(payload(img(markdown)['src'])['mermaid']).to eq('theme' => 'default')
    end

    it 'passes custom mermaid config in the url' do
      url = img(markdown, 'config' => { 'theme' => 'dark' })['src']
      expect(payload(url)['mermaid']).to eq('theme' => 'dark')
    end

    it 'keeps blank lines from breaking the diagram' do
      url = img("```mermaid!\ngraph TD\n\nA-->B\n```\n")['src']
      expect(payload(url)['code']).to eq("graph TD\n%%-\nA-->B")
    end

    it 'leaves other code blocks alone' do
      expect(render("```js\nx()\n```\n")).to eq("```js\nx()\n```\n")
    end
  end

  describe 'custom syntax' do
    it 'replaces @startmermaid ... @endmermaid with an image' do
      url = img("@startmermaid\ngraph TD; A-->B\n@endmermaid\n")['src']
      expect(payload(url)['code']).to eq('graph TD; A-->B')
    end

    it 'keeps escaped markers as plain text' do
      expect(render('\\@startmermaid x \\@endmermaid')).to eq('@startmermaid x @endmermaid')
    end
  end

  describe 'config' do
    it 'uses the configured css class' do
      expect(img("@startmermaid\nA\n@endmermaid", 'css' => { 'class' => 'chart' })['class']).to eq('chart')
    end

    it 'fills a {code} placeholder' do
      url = mermaid('src' => 'https://k/{code}.svg').get_url('A')
      expect(url).to match(%r{\Ahttps://k/[\w-]+\.svg\z})
    end

    it 'rejects unsupported placeholders' do
      expect { mermaid('src' => 'https://k/{other}').get_url('A') }
        .to raise_error(/No supported src/)
    end
  end

  describe 'pre-fetch mode' do
    let(:markdown) { "@startmermaid\nA\n@endmermaid" }
    let(:url) { mermaid.get_url('A') }

    it 'inlines the fetched svg' do
      stub_http(url, body: '<svg width="1"></svg>', content_type: 'image/svg+xml')
      expect(render(markdown, 'mode' => 'pre-fetch')).to eq('<svg class="mermaid" width="1"></svg>')
    end

    it 'falls back to the image url when fetching fails' do
      stub_http(url, body: 'down', status: 500)
      html = nil
      expect { html = render(markdown, 'mode' => 'pre-fetch') }.to output(/down/).to_stdout
      expect(Nokogiri::HTML5.fragment(html).at('img')['src']).to eq(url)
    end
  end

  it 'marks the processor handled when a diagram was rendered' do
    processor = mermaid
    process_markdown(processor, "@startmermaid\nA\n@endmermaid")
    expect(processor.handled).to be true
  end
end
