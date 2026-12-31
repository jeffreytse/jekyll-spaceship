# frozen_string_literal: true

require 'zlib'
require 'base64'

RSpec.describe 'Jekyll::Spaceship::KrokiProcessor' do
  let(:described_class) { Jekyll::Spaceship::KrokiProcessor }

  def kroki(config = {})
    build_processor(described_class, config)
  end

  def render(markdown, config = {})
    process_markdown(kroki(config), markdown)
  end

  def img(markdown, config = {})
    Nokogiri::HTML5.fragment(render(markdown, config)).at('img')
  end

  # The diagram source in a kroki url: deflate, then url-safe base64
  def decoded(url)
    Zlib::Inflate.inflate(Base64.urlsafe_decode64(url.split('/').last))
  end

  describe 'default config' do
    let(:config) { described_class.config }

    it 'renders through kroki.io' do
      expect(config['src']).to eq('https://kroki.io')
    end

    it 'links an image by default' do
      expect(config['mode']).to eq('default')
    end

    it 'uses the kroki css class' do
      expect(config['css']['class']).to eq('kroki')
    end

    it 'renders the languages kroki supports' do
      expect(config['languages']).to include('graphviz', 'dot', 'd2', 'bpmn', 'vegalite', 'wavedrom', 'excalidraw')
    end

    it 'leaves plantuml and mermaid to their own processors' do
      expect(config['languages']).not_to include('plantuml', 'mermaid')
    end

    it 'is not a default processor' do
      expect(Jekyll::Spaceship::Config::DEFAULT_CONFIG['processors']).not_to include('kroki-processor')
    end
  end

  describe 'code blocks' do
    let(:markdown) { "```graphviz\ndigraph { a -> b }\n```\n" }

    it 'replaces the block with an image' do
      expect(img(markdown)).not_to be_nil
    end

    it 'points the image at the svg of the diagram type' do
      expect(img(markdown)['src']).to start_with('https://kroki.io/graphviz/svg/')
    end

    it 'encodes the diagram with deflate and url-safe base64' do
      expect(decoded(img(markdown)['src'])).to eq('digraph { a -> b }')
    end

    it 'uses zlib (deflate with header) at best compression, as kroki expects' do
      payload = Base64.urlsafe_decode64(img(markdown)['src'].split('/').last)
      expect(payload.bytes.first(2)).to eq([0x78, 0xDA])
    end

    it 'sends dot diagrams as graphviz' do
      expect(img("```dot\ndigraph { a }\n```\n")['src']).to start_with('https://kroki.io/graphviz/svg/')
    end

    it 'uses the language as the diagram type' do
      expect(img("```d2\na -> b\n```\n")['src']).to start_with('https://kroki.io/d2/svg/')
    end

    it 'renders every default language' do
      described_class.config['languages'].each do |lang|
        expect(img("```#{lang}\nx\n```\n")).not_to be_nil, lang
      end
    end

    it 'accepts tilde fences and longer fences' do
      expect(img("~~~d2\na\n~~~\n")).not_to be_nil
      expect(img("````d2\na\n```\nb\n````\n")).not_to be_nil
      expect(decoded(img("````d2\na\n```\nb\n````\n")['src'])).to eq("a\n```\nb")
    end

    it 'removes the indentation of a block in a list item' do
      img = img("- item\n\n  ```d2\n  a -> b\n    c\n  ```\n")
      expect(decoded(img['src'])).to eq("a -> b\n  c")
    end

    it 'keeps the text around the block' do
      html = render("before\n\n```d2\na\n```\n\nafter\n")
      expect(html).to start_with("before\n\n<img").and end_with("\n\nafter\n")
    end

    it 'renders several blocks' do
      html = render("```d2\na\n```\n\n```dot\nb\n```\n")
      srcs = Nokogiri::HTML5.fragment(html).css('img').map { |i| i['src'] }
      expect(srcs.map { |s| s.split('/')[3] }).to eq(%w[d2 graphviz])
    end

    it 'leaves other code blocks alone' do
      markdown = "```ruby\nputs 1\n```\n\n```plantuml\nA -> B\n```\n\n```mermaid\ngraph TD\n```\n"
      expect(render(markdown)).to eq(markdown)
    end

    it 'does not take a longer fence name for a language' do
      markdown = "```d2x\na\n```\n\n```graphviz-ish\na\n```\n"
      expect(render(markdown)).to eq(markdown)
    end
  end

  describe 'config' do
    it 'renders only the configured languages' do
      markdown = "```graphviz\na\n```\n"
      expect(render(markdown, 'languages' => ['d2'])).to eq(markdown)
      expect(img("```d2\na\n```\n", 'languages' => ['d2'])).not_to be_nil
    end

    it 'uses a self-hosted server' do
      expect(img("```d2\na\n```\n", 'src' => 'https://kroki.example/')['src'])
        .to start_with('https://kroki.example/d2/svg/')
    end

    it 'uses the configured css class' do
      expect(img("```d2\na\n```\n", 'css' => { 'class' => 'diagram' })['class']).to eq('diagram')
    end
  end

  describe 'pre-fetch mode' do
    let(:markdown) { "```d2\na -> b\n```\n" }
    let(:url) { kroki.get_url('d2', 'a -> b') }

    it 'inlines the fetched svg' do
      stub_http(url, body: '<?xml version="1.0"?><svg width="1"></svg>', content_type: 'image/svg+xml')
      expect(render(markdown, 'mode' => 'pre-fetch')).to eq("<svg class=\"kroki\" width=\"1\" role=\"img\" aria-label=\"d2 diagram\"></svg>\n")
    end

    it 'keeps html labels, without scripts' do
      body = '<svg><foreignObject><p>Label</p><script>x()</script></foreignObject></svg>'
      stub_http(url, body: body, content_type: 'image/svg+xml')
      html = render(markdown, 'mode' => 'pre-fetch')
      expect(Nokogiri::HTML5.fragment(html).at('foreignObject, foreignobject').text).to eq('Label')
      expect(html).not_to include('script')
    end

    it 'drops the doctype, declaration and comments of the svg' do
      svg = <<~SVG
        <?xml version="1.0" encoding="UTF-8" standalone="no"?>
        <!DOCTYPE svg PUBLIC "-//W3C//DTD SVG 1.1//EN"
         "http://www.w3.org/Graphics/SVG/1.1/DTD/svg11.dtd">
        <!-- Generated by graphviz -->
        <svg width="1"></svg>
      SVG
      stub_http(url, body: svg, content_type: 'image/svg+xml')
      expect(render(markdown, 'mode' => 'pre-fetch')).to eq("<svg class=\"kroki\" width=\"1\" role=\"img\" aria-label=\"d2 diagram\"></svg>\n")
    end

    it 'fetches a diagram once' do
      stub_http(url, body: '<svg></svg>', content_type: 'image/svg+xml')
      2.times { render(markdown, 'mode' => 'pre-fetch') }
      expect(Net::HTTP).to have_received(:start).once
    end

    it 'leaves the code block and warns when kroki rejects the diagram' do
      stub_http(url, body: 'Error 400: syntax error', content_type: 'text/plain', status: 400)
      html = nil
      expect(logged { html = render(markdown, 'mode' => 'pre-fetch') }).to match(/400: Error 400: syntax error/)
      expect(html).to eq(markdown)
    end

    it 'leaves the code block when kroki cannot be reached' do
      allow(Net::HTTP).to receive(:start).and_raise(SocketError, 'getaddrinfo failed')
      html = nil
      expect(logged { html = render(markdown, 'mode' => 'pre-fetch') }).to match(/getaddrinfo failed/)
      expect(html).to eq(markdown)
    end
  end

  describe 'accessibility' do
    it 'describes the image by its diagram language' do
      img = img("```d2\na -> b\n```\n")
      expect([img['alt'], img['loading'], img['decoding']]).to eq(['d2 diagram', 'lazy', 'async'])
    end
  end

  describe 'handled flag' do
    it 'is set when a diagram was rendered' do
      processor = kroki
      process_markdown(processor, "```d2\na\n```\n")
      expect(processor.handled).to be true
    end

    it 'is not set without diagrams' do
      processor = kroki
      process_markdown(processor, "```ruby\na\n```\n")
      expect(processor.handled).to be_falsey
    end
  end

  describe 'skip check' do
    it 'needs a fenced block of a configured language' do
      expect(["```d2\na\n```", "~~~dot\na\n~~~", "```ruby\na\n```", 'd2 plain']
        .map { |m| kroki.markdown_may_apply?(m) }).to eq([true, true, false, false])
    end
  end
end
