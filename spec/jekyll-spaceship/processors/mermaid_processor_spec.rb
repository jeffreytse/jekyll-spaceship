# frozen_string_literal: true

require 'zlib'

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

  # The JSON payload encoded in a mermaid.ink url: deflated with a zlib
  # header after pako:, else only in base64
  def payload(url)
    encoded = url.split('/').last
    pako = encoded.delete_prefix!('pako:')
    data = Base64.urlsafe_decode64(encoded + ('=' * (-encoded.size % 4)))
    JSON.parse(pako ? Zlib::Inflate.inflate(data) : data)
  end

  describe 'default config' do
    it 'renders through mermaid.ink, compressed' do
      expect(described_class.config['src']).to eq('https://mermaid.ink/svg/pako:{pako}')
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
    let(:page) { Struct.new(:site, :relative_path).new(site, '_posts/2024-01-01-post.md') }
    let(:mmdc) { File.join(source, 'node_modules', '.bin', 'mmdc') }
    let(:calls) { [] }
    let(:markdown) { "@startmermaid\nA\n@endmermaid" }
    let(:status) { instance_double(Process::Status, success?: true) }
    let(:svg) { '<svg id="x"><style>p{content:"\201C"}</style></svg>' }

    # a site with its own Mermaid CLI; running it is stubbed, nothing runs
    before do
      FileUtils.mkdir_p(File.dirname(mmdc))
      File.write(mmdc, '')
      File.chmod(0o755, mmdc)
      Jekyll::Spaceship::DiagramFiles.files.clear
      allow(Jekyll::Spaceship::LocalDiagram).to receive(:capture) do |*args, stdin_data:, **|
        calls << { args: args, code: stdin_data,
                   config: JSON.parse(File.read(args[args.index('-c') + 1])) }
        File.write(args[args.index('-o') + 1], svg)
        ['', '', status]
      end
    end

    after { FileUtils.rm_rf(source) }

    def local(markdown, config = {})
      processor = mermaid(config)
      processor.instance_variable_set(:@page, page)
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
        allow(Jekyll::Spaceship::LocalDiagram).to receive(:capture).and_raise(Errno::EACCES, 'mmdc')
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
        expect(Jekyll::Spaceship::LocalDiagram).not_to have_received(:capture)
      end

      it 'names the page when mmdc fails' do
        allow(status).to receive(:success?).and_return(false)
        stub_http(mermaid.get_url('A'), body: '<svg></svg>', content_type: 'image/svg+xml')
        expect(logged { local(markdown, mode) }).to match(%r{_posts/2024-01-01-post\.md.*mmdc failed})
      end

      context 'with server_fallback: false' do
        let(:private_mode) { mode.merge('server_fallback' => false) }

        it 'shows the source instead of sending the diagram to mermaid.ink' do
          allow(status).to receive(:success?).and_return(false)
          html = nil
          log = logged { html, = local("```mermaid!\ngraph TD; A-->B\n```\n", private_mode) }
          expect(html).to eq("```mermaid\ngraph TD; A-->B\n```\n")
          expect(log).to match(/server_fallback is false/)
          expect(Net::HTTP).not_to have_received(:start)
        end

        it 'still renders with mmdc' do
          html, = local(markdown, private_mode)
          expect(html).to start_with('<svg class="mermaid"')
        end
      end

      context 'with an mmdc that hangs' do
        let(:groups) { [] }

        # a real command: a shell script whose child sleeps too
        before do
          allow(Jekyll::Spaceship::LocalDiagram).to receive(:capture).and_call_original
          allow(Open3).to receive(:popen3).and_wrap_original do |original, *args, **options, &block|
            original.call(*args, **options) do |*streams|
              groups << streams.last.pid
              block.call(*streams)
            end
          end
          File.write(mmdc, "#!/bin/sh\nsleep 30 &\nsleep 30\n")
        end

        def gone?(group)
          100.times do
            Process.kill(0, -group)
            sleep 0.05
          end
          false
        rescue Errno::ESRCH
          true
        end

        it 'stops it after mmdc_timeout and falls back', skip: (Gem.win_platform? ? 'needs sh' : false) do
          stub_http(mermaid.get_url('A'), body: '<svg width="1"></svg>', content_type: 'image/svg+xml')
          html = nil
          started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
          log = logged { html, = local(markdown, mode.merge('mmdc_timeout' => 1)) }
          expect(Process.clock_gettime(Process::CLOCK_MONOTONIC) - started).to be < 20
          expect(log).to match(/mmdc timed out after 1 seconds/)
          expect(html).to start_with('<svg class="mermaid" width="1"')
          # the script and its sleeping child are gone
          expect(groups.size).to eq(1)
          expect(gone?(groups.first)).to be true
        end

        it 'waits 60 seconds by default' do
          expect(described_class.config['mmdc_timeout']).to eq(60)
        end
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
      expect(Jekyll::Spaceship::LocalDiagram).not_to have_received(:capture)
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

  describe 'where diagrams are found' do
    def code_of(markdown)
      payload(img(markdown)['src'])['code']
    end

    it 'renders a fence in a blockquote, inside the quote' do
      html = render("> quote\n>\n> ```mermaid!\n> graph TD; Q1-->Q2\n> ```\n")
      expect(html).to match(/\A> quote\n>\n> <img class="mermaid" [^\n]*>\n\z/)
      expect(code_of(html)).to eq('graph TD; Q1-->Q2')
    end

    it 'renders a fence in an alert' do
      html = render("> [!NOTE]\n> ```mermaid!\n> graph TD; N1-->N2\n> ```\n")
      expect(html).to start_with("> [!NOTE]\n> <img")
      expect(code_of(html)).to eq('graph TD; N1-->N2')
    end

    it 'renders custom markers in a blockquote' do
      expect(code_of("> @startmermaid\n> graph TD; A-->B\n> @endmermaid\n")).to eq('graph TD; A-->B')
    end

    it 'renders a fence in an ordered list item' do
      expect(code_of("1. item\n\n   ```mermaid!\n   graph TD; L1-->L2\n   ```\n")).to eq('graph TD; L1-->L2')
    end

    it 'renders a tilde fence' do
      expect(code_of("~~~mermaid!\ngraph TD; T1-->T2\n~~~\n")).to eq('graph TD; T1-->T2')
    end

    it 'leaves what follows the fence name out of the diagram' do
      expect(code_of("```mermaid! {.big}\ngraph TD; A-->B\n```\n")).to eq('graph TD; A-->B')
    end

    [
      ['inline code with three backticks', "Use ```mermaid! inline``` in text.\n"],
      ['a fence shown in a longer fence', "````text\n```mermaid!\ngraph TD; A-->B\n```\n````\n"],
      ['a fence shown in a tilde fence', "~~~text\n```mermaid!\ngraph TD; A-->B\n```\n~~~\n"],
      ['markers in another fence', "```text\n@startmermaid\ngraph TD; A-->B\n@endmermaid\n```\n"],
      ['markers in code spans', "Write `@startmermaid` and `@endmermaid`.\n"],
      ['indented code', "Text\n\n    ```mermaid!\n    graph TD; A-->B\n    ```\n"]
    ].each do |name, markdown|
      it "leaves #{name} alone" do
        processor = mermaid
        expect(process_markdown(processor, markdown)).to eq(markdown)
        expect(processor.handled).to be_falsey
      end
    end
  end

  describe 'diagram urls' do
    let(:url) { img("```mermaid!\ngraph TD; A-->B\n```\n")['src'] }

    it 'deflates the diagram with a zlib header, in url-safe base64' do
      encoded = url[%r{\Ahttps://mermaid\.ink/svg/pako:([\w-]+)\z}, 1]
      expect(encoded).not_to be_nil
      expect(Base64.urlsafe_decode64(encoded + ('=' * (-encoded.size % 4)))[0, 2].unpack('C2')).to eq([0x78, 0xDA])
      expect(payload(url)).to eq('code' => 'graph TD; A-->B', 'mermaid' => { 'theme' => 'default' })
    end

    it 'keeps a {code} placeholder in plain base64' do
      url = mermaid('src' => 'https://mermaid.ink/img/{code}').get_url('graph TD; A-->B')
      encoded = url.delete_prefix('https://mermaid.ink/img/')
      expect(JSON.parse(Base64.urlsafe_decode64(encoded + ('=' * (-encoded.size % 4))))['code']).to eq('graph TD; A-->B')
    end

    it 'appends the base64 diagram to a src without a placeholder' do
      url = mermaid('src' => 'https://mermaid.ink/svg/').get_url('A')
      expect(payload(url)['code']).to eq('A')
      expect(url).not_to include('pako:')
    end

    it 'fills a {pako} placeholder' do
      url = mermaid('src' => 'https://k/svg/pako:{pako}?bgColor=white').get_url('A')
      expect(url).to match(%r{\Ahttps://k/svg/pako:[\w-]+\?bgColor=white\z})
    end

    it 'is much shorter than base64 for a larger diagram' do
      code = (1..40).map { |i| "  node#{i}[Step #{i}] --> node#{i + 1}[Step #{i + 1}]" }.join("\n")
      pako = mermaid.get_url("graph TD\n#{code}")
      plain = mermaid('src' => 'https://mermaid.ink/svg/{code}').get_url("graph TD\n#{code}")
      expect(pako.size).to be < plain.size / 3
    end

    it 'leaves the block as code when src has an unsupported placeholder' do
      html = nil
      log = logged { html = render("```mermaid!\ngraph TD; A-->B\n```\n", 'src' => 'https://k/{other}') }
      expect(html).to eq("```mermaid\ngraph TD; A-->B\n```\n")
      expect(log).to match(/unsupported placeholder.*\{other\}/)
    end

    context 'with a diagram too long for a URL' do
      # random labels: they don't compress
      let(:code) do
        "graph TD\n#{(1..700).map { |i| "  A#{i}[#{Digest::SHA256.hexdigest(i.to_s)[0, 24]}] --> B#{i}" }.join("\n")}"
      end

      before { described_class.reset_long_urls }

      it 'warns once per url, suggesting local rendering' do
        log = logged { render("```mermaid!\n#{code}\n```\n\n@startmermaid\n#{code}\n@endmermaid\n") }
        expect(log.lines.size).to eq(1)
        expect(log).to match(/URL of \d{4,} characters.*pre-build/)
      end

      it 'does not warn for a short diagram' do
        expect(logged { render("```mermaid!\ngraph TD; A-->B\n```\n") }).to be_empty
      end
    end
  end

  describe 'text alternative' do
    it "uses the diagram's accTitle" do
      img = img("```mermaid!\ngraph TD\n  accTitle: Login <flow> & \"more\"\n  accDescr: User logs in\n  L-->M\n```\n")
      expect(img['alt']).to eq('Login <flow> & "more"')
    end

    it 'uses the title of a front matter block' do
      expect(img("```mermaid!\n---\ntitle: Checkout\n---\ngraph TD; A-->B\n```\n")['alt']).to eq('Checkout')
    end

    it 'labels an inlined svg with the accTitle' do
      markdown = "@startmermaid\ngraph TD\n  accTitle: Login\n  A-->B\n@endmermaid"
      stub_http(mermaid.get_url("graph TD\n  accTitle: Login\n  A-->B"), body: '<svg></svg>', content_type: 'image/svg+xml')
      svg = Nokogiri::HTML5.fragment(render(markdown, 'mode' => 'pre-fetch')).at('svg')
      expect([svg['role'], svg['aria-label']]).to eq(%w[img Login])
    end
  end

  describe 'fetched svg' do
    let(:svg) do
      '<svg id="mermaid-svg" aria-labelledby="chart-title-mermaid-svg">' \
        '<style xmlns="http://www.w3.org/1999/xhtml">@import url("https://cdnjs.cloudflare.com/ajax/libs/font-awesome/7.2.0/css/all.min.css");</style>' \
        '<style>#mermaid-svg{fill:#333;}#mermaid-svg .edge{stroke:red;}</style>' \
        '<title id="chart-title-mermaid-svg">T</title>' \
        '<marker id="mermaid-svg_flowchart-v2-pointEnd"></marker>' \
        '<path marker-end="url(#mermaid-svg_flowchart-v2-pointEnd)" filter="url(#mermaid-svg-drop-shadow)"></path></svg>'
    end
    let(:markdown) { "@startmermaid\ngraph TD; A-->B\n@endmermaid\n\n@startmermaid\ngraph TD; C-->D\n@endmermaid\n" }

    def fetched
      ['graph TD; A-->B', 'graph TD; C-->D'].each do |code|
        stub_http(mermaid.get_url(code), body: svg, content_type: 'image/svg+xml')
      end
      Nokogiri::HTML5.fragment(render(markdown, 'mode' => 'pre-fetch'))
    end

    it 'gives each diagram its own id' do
      ids = fetched.css('svg').map { |s| s['id'] }
      expect(ids.uniq.size).to eq(2)
      expect(ids).to all(match(/\Amermaid-\h{16}\z/))
    end

    it "rewrites the references to the svg's id" do
      doc = fetched
      svg = doc.at('svg')
      id = svg['id']
      expect(doc.to_html).not_to include('mermaid-svg')
      expect(svg.css('style').map(&:text).join).to include("##{id}{fill:#333;}##{id} .edge")
      expect(svg.at('path')['marker-end']).to eq("url(##{id}_flowchart-v2-pointEnd)")
      expect(svg.at('path')['filter']).to eq("url(##{id}-drop-shadow)")
      expect(svg['aria-labelledby']).to eq("chart-title-#{id}")
    end

    it 'loads no stylesheet from another site' do
      html = fetched.to_html
      expect(html).not_to match(/@import|cdnjs/)
    end
  end

  describe 'failures' do
    let(:page) { Struct.new(:relative_path).new('_posts/2024-01-01-post.md') }

    def on_page(markdown, config)
      processor = mermaid(config)
      processor.instance_variable_set(:@page, page)
      process_markdown(processor, markdown)
    end

    it 'keeps the source as code when mermaid.ink refuses the diagram' do
      stub_http(mermaid.get_url('this is not ] a diagram (('), body: 'Bad Request', status: 400)
      html = nil
      log = logged { html = on_page("```mermaid!\nthis is not ] a diagram ((\n```\n", 'mode' => 'pre-fetch') }
      expect(html).to eq("```mermaid\nthis is not ] a diagram ((\n```\n")
      expect(log).to match(%r{_posts/2024-01-01-post\.md.*400})
    end

    it 'links the diagram when mermaid.ink times out' do
      allow(Net::HTTP).to receive(:start).and_raise(Net::ReadTimeout)
      html = nil
      log = logged { html = on_page("```mermaid!\ngraph TD; A-->B\n```\n", 'mode' => 'pre-fetch') }
      expect(Nokogiri::HTML5.fragment(html).at('img')['src']).to eq(mermaid.get_url('graph TD; A-->B'))
      expect(log).to match(/can't be reached/)
    end

    it 'uses the configured timeouts in pre-fetch mode' do
      stub_http(mermaid.get_url('A'), body: '<svg></svg>', content_type: 'image/svg+xml')
      render("@startmermaid\nA\n@endmermaid", 'mode' => 'pre-fetch', 'timeout' => { 'open' => 1, 'read' => 2 })
      expect(Net::HTTP).to have_received(:start).with(anything, anything, hash_including(open_timeout: 1, read_timeout: 2))
    end

    it 'has server_fallback on by default' do
      expect(described_class.config['server_fallback']).to be true
    end
  end
end
