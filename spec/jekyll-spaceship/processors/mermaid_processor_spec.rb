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

    # mindmaps (#96) and other diagrams are structured by indentation
    it 'keeps the indentation of the diagram' do
      url = img("```mermaid!\nmindmap\n  root((x))\n    A\n      B\n```\n")['src']
      expect(payload(url)['code']).to eq("mindmap\n  root((x))\n    A\n      B")
    end

    it 'removes only the indentation all lines share' do
      url = img("- item\n\n  ```mermaid!\n  mindmap\n    root\n\n      A\n  ```\n")['src']
      expect(payload(url)['code']).to eq("mindmap\n  root\n%%-\n    A")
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

    context "with GitHub's mermaid fence" do
      let(:github) { { 'syntax' => { 'code' => 'mermaid' } } }

      it 'renders ```mermaid blocks' do
        expect(payload(img("```mermaid\ngraph TD; A-->B\n```\n", github)['src'])['code'])
          .to eq('graph TD; A-->B')
      end

      it 'leaves fences that only start with the name alone' do
        markdown = "```mermaid!\nA\n```\n\n```mermaidjs\nB\n```\n"
        expect(render(markdown, github)).to eq(markdown)
      end
    end

    it 'does not take a longer fence name for the configured one' do
      expect(render("```mermaid!x\nA\n```\n")).to eq("```mermaid!x\nA\n```\n")
    end

    it 'rejects unsupported placeholders' do
      expect { mermaid('src' => 'https://k/{other}').get_url('A') }
        .to raise_error(/No supported src/)
    end
  end

  describe 'accessibility' do
    it 'describes the image as a Mermaid diagram' do
      img = img("```mermaid!\ngraph TD; A-->B\n```\n")
      expect([img['alt'], img['loading'], img['decoding']]).to eq(['Mermaid diagram', 'lazy', 'async'])
    end
  end

  describe 'pre-fetch mode' do
    let(:markdown) { "@startmermaid\nA\n@endmermaid" }
    let(:url) { mermaid.get_url('A') }

    it 'inlines the fetched svg' do
      stub_http(url, body: '<svg width="1"></svg>', content_type: 'image/svg+xml')
      expect(render(markdown, 'mode' => 'pre-fetch')).to eq('<svg class="mermaid" width="1" role="img" aria-label="Mermaid diagram"></svg>')
    end

    it 'keeps html labels, without scripts' do
      body = '<svg><foreignObject><div onclick="x()"><span>Label</span><script>x()</script></div></foreignObject></svg>'
      stub_http(url, body: body, content_type: 'image/svg+xml')
      html = render(markdown, 'mode' => 'pre-fetch')
      expect(Nokogiri::HTML5.fragment(html).at('foreignObject, foreignobject').text).to eq('Label')
      expect(html).not_to match(/onclick|script/)
    end

    it 'adds the css class to a class the svg already has' do
      stub_http(url, body: '<svg class="flowchart" width="1"></svg>', content_type: 'image/svg+xml')
      expect(render(markdown, 'mode' => 'pre-fetch')).to eq('<svg class="mermaid flowchart" width="1" role="img" aria-label="Mermaid diagram"></svg>')
    end

    it 'falls back to the image url when fetching fails' do
      stub_http(url, body: 'down', status: 500)
      html = nil
      expect(logged { html = render(markdown, 'mode' => 'pre-fetch') }).to match(/down/)
      expect(Nokogiri::HTML5.fragment(html).at('img')['src']).to eq(url)
    end
  end

  describe 'local rendering with mmdc' do
    let(:source) { Dir.mktmpdir('site') }
    let(:site) { Struct.new(:source, :baseurl, :dest).new(source, '/blog', File.join(source, '_site')) }
    let(:mmdc) { File.join(source, 'node_modules', '.bin', 'mmdc') }
    let(:calls) { [] }
    let(:markdown) { "@startmermaid\nA\n@endmermaid" }
    let(:status) { instance_double(Process::Status, success?: true) }
    let(:svg) { '<svg id="x"><style>p{content:"\201C"}</style></svg>' }

    # a site with its own Mermaid CLI; Open3 is stubbed, nothing runs
    before do
      FileUtils.mkdir_p(File.dirname(mmdc))
      File.write(mmdc, '')
      File.chmod(0o755, mmdc)
      Jekyll::Spaceship::DiagramFiles.files.clear
      allow(Open3).to receive(:capture3) do |*args, stdin_data:|
        calls << { args: args, code: stdin_data,
                   config: JSON.parse(File.read(args[args.index('-c') + 1])) }
        File.write(args[args.index('-o') + 1], svg)
        ['', '', status]
      end
    end

    after { FileUtils.rm_rf(source) }

    def local(markdown, config = {})
      processor = mermaid(config)
      processor.instance_variable_set(:@page, Struct.new(:site).new(site))
      [process_markdown(processor, markdown), processor]
    end

    context 'with pre-build-inline' do
      let(:mode) { { 'mode' => 'pre-build-inline' } }

      it 'inlines the svg, keeping backslashes' do
        html, = local(markdown, mode)
        expect(html).to eq('<svg class="mermaid" id="x" role="img" aria-label="Mermaid diagram"><style>p{content:"\201C"}</style></svg>')
      end

      it "runs the site's mmdc with the code on stdin and the mermaid config" do
        local(markdown, mode.merge('config' => { 'theme' => 'dark' }))
        expect(calls.first).to include(code: 'A', config: { 'theme' => 'dark' })
        expect(calls.first[:args].first).to eq(mmdc)
      end

      it 'gives each diagram its own svg id' do
        local("@startmermaid\nA\n@endmermaid\n@startmermaid\nB\n@endmermaid", mode)
        ids = calls.map { |c| c[:args][c[:args].index('-I') + 1] }
        expect(ids.uniq.size).to eq(2)
        expect(ids).to all(match(/\Amermaid-\h{16}\z/))
      end

      it 'passes mmdc_args' do
        local(markdown, mode.merge('mmdc_args' => ['-p', 'puppeteer.json']))
        expect(calls.first[:args].last(2)).to eq(['-p', 'puppeteer.json'])
      end

      it 'renders a diagram once' do
        2.times { local(markdown, mode) }
        expect(calls.size).to eq(1)
      end

      it 'falls back to mermaid.ink when mmdc fails' do
        allow(status).to receive(:success?).and_return(false)
        stub_http(mermaid.get_url('A'), body: '<svg width="1"></svg>', content_type: 'image/svg+xml')
        html = nil
        expect(logged { html, = local(markdown, mode) }).to match(/mmdc failed/)
        expect(html).to eq('<svg class="mermaid" width="1" role="img" aria-label="Mermaid diagram"></svg>')
      end

      it 'falls back when mmdc cannot be started' do
        allow(Open3).to receive(:capture3).and_raise(Errno::EACCES, 'mmdc')
        stub_http(mermaid.get_url('A'), body: 'down', status: 500)
        html = nil
        expect(logged { html, = local(markdown, mode) }).to match(/mmdc failed.*Permission denied/)
        expect(Nokogiri::HTML5.fragment(html).at('img')['src']).to eq(mermaid.get_url('A'))
      end

      it 'falls back when mmdc is not installed' do
        FileUtils.rm(mmdc)
        stub_const('ENV', ENV.to_h.merge('PATH' => ''))
        stub_http(mermaid.get_url('A'), body: 'down', status: 500)
        expect(logged { local(markdown, mode) }).to match(/mmdc not found/)
        expect(Open3).not_to have_received(:capture3)
      end
    end

    context 'with pre-build' do
      let(:mode) { { 'mode' => 'pre-build' } }

      it 'links an svg file under the site baseurl' do
        html, = local(markdown, mode)
        expect(Nokogiri::HTML5.fragment(html).at('img')['src'])
          .to match(%r{\A/blog/assets/mermaid/\h{16}\.svg\z})
      end

      it 'writes the svg into the site when the site is written' do
        html, = local(markdown, mode)
        Jekyll::Spaceship::DiagramFiles.write(site)
        path = Nokogiri::HTML5.fragment(html).at('img')['src'].delete_prefix('/blog/')
        expect(File.read(File.join(site.dest, path))).to eq(svg)
      end

      it 'leaves an unchanged svg file alone' do
        local(markdown, mode)
        Jekyll::Spaceship::DiagramFiles.write(site)
        allow(File).to receive(:write).and_call_original
        Jekyll::Spaceship::DiagramFiles.write(site)
        expect(File).not_to have_received(:write)
      end

      it 'registers the svg again for a page restored from the page cache' do
        _, processor = local(markdown, mode)
        page = processor.page
        Jekyll::Spaceship::DiagramFiles.files.clear
        processor.restore_from_cache(page, true)
        expect(Jekyll::Spaceship::DiagramFiles.files.values).to eq([svg])
      end
    end

    it 'does not run mmdc in the default mode' do
      local(markdown)
      expect(Open3).not_to have_received(:capture3)
    end
  end

  it 'marks the processor handled when a diagram was rendered' do
    processor = mermaid
    process_markdown(processor, "@startmermaid\nA\n@endmermaid")
    expect(processor.handled).to be true
  end

  describe 'skip check' do
    it 'needs a diagram marker in markdown' do
      expect(["```mermaid!\nA\n```", "@startmermaid\nA", 'plain'].map { |m| mermaid.markdown_may_apply?(m) })
        .to eq([true, true, false])
    end

    it 'always applies when a marker uses regexp syntax' do
      expect(mermaid('syntax' => { 'code' => 'mermaid.?' }).markdown_may_apply?('plain')).to be true
    end
  end
end
