# frozen_string_literal: true

require 'base64'
require 'zlib'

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

  # The diagram source encoded in a default plantuml url: deflated, then
  # base64 with PlantUML's alphabet
  def decoded(url)
    data = url[%r{/([0-9A-Za-z_-]+)\z}, 1]
    deflated = Base64.decode64(data.tr('0-9A-Za-z\\-_', 'A-Za-z0-9+/'))
    Zlib::Inflate.new(-Zlib::MAX_WBITS).inflate(deflated).force_encoding('UTF-8')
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
      expect(img(markdown)['src']).to match(%r{\Ahttps://www\.plantuml\.com/plantuml/svg/[0-9A-Za-z_-]+\z})
    end

    it 'encodes the diagram wrapped in @startuml/@enduml' do
      expect(decoded(img(markdown)['src'])).to eq("@startuml\nBob -> Alice : hello\n@enduml")
    end

    it 'accepts longer fences' do
      expect(img("````plantuml!\nA -> B\n````\n")).not_to be_nil
    end

    it 'renders the plain plantuml fence when configured' do
      img = img("```plantuml\nA -> B\n```\n", 'syntax' => { 'code' => 'plantuml' })
      expect(decoded(img['src'])).to eq("@startuml\nA -> B\n@enduml")
    end

    it 'does not take a longer fence name for the configured one' do
      markdown = "```plantuml!\nA\n```\n"
      expect(render(markdown, 'syntax' => { 'code' => 'plantuml' })).to eq(markdown)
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

    it "appends the diagram in PlantUML's encoding to a custom server" do
      url = plantuml('src' => 'https://k/svg/').get_url('Bob -> Alice : hello')
      expect(url).to eq('https://k/svg/SyfFKj2rKt3CoKnELR1Io4ZDoSa70000')
    end

    it 'fills an {encoded} placeholder' do
      url = plantuml('src' => 'https://k/{encoded}.svg').get_url('Bob -> Alice : hello')
      expect(url).to eq('https://k/SyfFKj2rKt3CoKnELR1Io4ZDoSa70000.svg')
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
      expect(render(markdown, 'mode' => 'pre-fetch'))
        .to eq('<svg class="plantuml" width="1" role="img" aria-label="PlantUML diagram"></svg>')
    end

    it 'falls back to the image url when fetching fails' do
      stub_http(url, body: 'down', status: 500)
      html = nil
      expect(logged { html = render(markdown, 'mode' => 'pre-fetch') }).to match(/down/)
      expect(Nokogiri::HTML5.fragment(html).at('img')['src']).to eq(url)
    end
  end

  describe 'local rendering with plantuml' do
    let(:source) { Dir.mktmpdir('site') }
    let(:site) { Struct.new(:source, :baseurl, :dest).new(source, '/blog', File.join(source, '_site')) }
    let(:bin) { File.join(source, 'bin') }
    let(:calls) { [] }
    let(:markdown) { "@startuml\nA -> B\n@enduml" }
    let(:code) { "@startuml\nA -> B\n@enduml" }
    let(:status) { instance_double(Process::Status, success?: true) }
    let(:svg) { '<svg width="10"><text>\\n</text></svg>' }
    let(:stderr) { '' }

    # a plantuml command on PATH; Open3 is stubbed, nothing runs
    before do
      FileUtils.mkdir_p(bin)
      File.write(File.join(bin, 'plantuml'), '')
      File.chmod(0o755, File.join(bin, 'plantuml'))
      stub_const('ENV', ENV.to_h.merge('PATH' => bin))
      Jekyll::Spaceship::DiagramFiles.files.clear
      allow(Open3).to receive(:capture3) do |*args, stdin_data:|
        calls << { args: args, code: stdin_data }
        [status.success? ? svg : '<svg>error</svg>', stderr, status]
      end
    end

    after { FileUtils.rm_rf(source) }

    def local(markdown, config = {})
      processor = plantuml(config)
      processor.instance_variable_set(:@page, Struct.new(:site).new(site))
      [process_markdown(processor, markdown), processor]
    end

    context 'with pre-build-inline' do
      let(:mode) { { 'mode' => 'pre-build-inline' } }

      it 'inlines the svg, keeping backslashes' do
        html, = local(markdown, mode)
        expect(html).to eq('<svg class="plantuml" width="10" role="img" aria-label="PlantUML diagram"><text>\\n</text></svg>')
      end

      it 'runs plantuml from PATH with the diagram on stdin' do
        local(markdown, mode)
        expect(calls.first[:args]).to eq([File.join(bin, 'plantuml'), '-tsvg', '-pipe', '-charset', 'UTF-8'])
        expect(calls.first[:code]).to eq(code)
      end

      it 'runs a configured jar with java, headless' do
        File.write(File.join(source, 'plantuml.jar'), '')
        local(markdown, mode.merge('jar' => 'plantuml.jar', 'java' => '/opt/java'))
        expect(calls.first[:args].first(4))
          .to eq(['/opt/java', '-Djava.awt.headless=true', '-jar', File.join(source, 'plantuml.jar')])
      end

      it 'passes plantuml_args' do
        local(markdown, mode.merge('plantuml_args' => ['-config', 'skin.cfg']))
        expect(calls.first[:args].last(2)).to eq(['-config', 'skin.cfg'])
      end

      it 'renders a diagram once' do
        2.times { local(markdown, mode) }
        expect(calls.size).to eq(1)
      end

      it 'renders a diagram again with other arguments' do
        local(markdown, mode)
        local(markdown, mode.merge('plantuml_args' => ['-DPLANTUML_LIMIT_SIZE=8192']))
        expect(calls.size).to eq(2)
      end

      context 'when the diagram has an error' do
        let(:status) { instance_double(Process::Status, success?: false, exitstatus: 200) }
        let(:stderr) { "ERROR\n2\nSyntax Error? (Assumed diagram type: class)\n" }

        it "shows plantuml's error image without asking the server" do
          html = nil
          expect(logged { html, = local(markdown, mode) })
            .to match(/errors in a diagram, showing them: ERROR 2 Syntax Error\? \(Assumed diagram type: class\)/)
          expect(html).to eq('<svg class="plantuml" role="img" aria-label="PlantUML diagram">error</svg>')
        end
      end

      context 'when plantuml fails otherwise' do
        let(:status) { instance_double(Process::Status, success?: false, exitstatus: 1) }
        let(:stderr) { "Exception in thread main\n" }

        it "warns with plantuml's message and falls back to the server" do
          stub_http(plantuml.get_url(code), body: '<svg width="1"></svg>', content_type: 'image/svg+xml')
          html = nil
          expect(logged { html, = local(markdown, mode) }).to match(/plantuml failed: Exception in thread main/)
          expect(html).to eq('<svg class="plantuml" width="1" role="img" aria-label="PlantUML diagram"></svg>')
        end
      end

      it 'falls back when plantuml cannot be started' do
        allow(Open3).to receive(:capture3).and_raise(Errno::ENOENT, 'java')
        stub_http(plantuml.get_url(code), body: 'down', status: 500)
        html = nil
        expect(logged { html, = local(markdown, mode) }).to match(/plantuml failed.*No such file/)
        expect(Nokogiri::HTML5.fragment(html).at('img')['src']).to eq(plantuml.get_url(code))
      end

      it 'falls back when plantuml is not installed' do
        stub_const('ENV', ENV.to_h.merge('PATH' => ''))
        stub_http(plantuml.get_url(code), body: 'down', status: 500)
        expect(logged { local(markdown, mode) }).to match(/plantuml not found/)
        expect(Open3).not_to have_received(:capture3)
      end

      it 'falls back when the configured jar is missing' do
        stub_http(plantuml.get_url(code), body: 'down', status: 500)
        expect(logged { local(markdown, mode.merge('jar' => 'nope.jar')) })
          .to match(%r{plantuml jar not found: .*/nope\.jar})
        expect(Open3).not_to have_received(:capture3)
      end
    end

    context 'with pre-build' do
      let(:mode) { { 'mode' => 'pre-build' } }

      it 'links an svg file under the site baseurl' do
        html, = local(markdown, mode)
        expect(Nokogiri::HTML5.fragment(html).at('img')['src'])
          .to match(%r{\A/blog/assets/plantuml/\h{16}\.svg\z})
      end

      it 'writes the svg into the site when the site is written' do
        html, = local(markdown, mode.merge('svg_dir' => 'img/uml'))
        Jekyll::Spaceship::DiagramFiles.write(site)
        path = Nokogiri::HTML5.fragment(html).at('img')['src'].delete_prefix('/blog/')
        expect(path).to start_with('img/uml/')
        expect(File.read(File.join(site.dest, path))).to eq(svg)
      end

      it 'registers the svg again for a page restored from the page cache' do
        _, processor = local(markdown, mode)
        Jekyll::Spaceship::DiagramFiles.files.clear
        processor.restore_from_cache(processor.page, true)
        expect(Jekyll::Spaceship::DiagramFiles.files.values).to eq([svg])
      end
    end

    context 'with server_fallback: false' do
      let(:offline) { { 'server_fallback' => false } }

      before { stub_const('ENV', ENV.to_h.merge('PATH' => '')) }

      %w[pre-build pre-build-inline].each do |mode|
        it "never sends the diagram to the server when PlantUML is missing (#{mode})" do
          html = nil
          log = logged { html, = local(markdown, offline.merge('mode' => mode)) }
          expect(Net::HTTP).not_to have_received(:start)
          expect(html).not_to include('plantuml.com')
          expect(log).to match(/not sent to the server/)
        end
      end

      it 'shows the source as a code block instead' do
        html, = local("> @startuml\n> A -> B\n> @enduml\n", offline.merge('mode' => 'pre-build'))
        quote = Nokogiri::HTML5.fragment(markdown_to_html(html)).at('blockquote')
        expect(quote.at('pre code').text).to eq("@startuml\nA -> B\n@enduml\n")
      end

      it 'is not used while PlantUML renders the diagram' do
        stub_const('ENV', ENV.to_h.merge('PATH' => bin))
        html, = local(markdown, offline.merge('mode' => 'pre-build-inline'))
        expect(html).to start_with('<svg class="plantuml"')
      end
    end

    it 'does not run plantuml in the default mode' do
      local(markdown)
      expect(Open3).not_to have_received(:capture3)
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

  describe 'code' do
    it 'leaves markers in code spans alone' do
      markdown = "Use `@startuml` and `@enduml` to wrap, or ``@startuml A @enduml``.\n"
      expect(render(markdown)).to eq(markdown)
    end

    it 'leaves markers in other fenced blocks alone' do
      markdown = "```text\n@startuml\nA -> B\n@enduml\n```\n"
      expect(render(markdown)).to eq(markdown)
    end

    it 'leaves a plantuml! fence shown inside a longer fence alone' do
      markdown = "````text\n```plantuml!\nA -> B\n```\n````\n"
      expect(render(markdown)).to eq(markdown)
    end

    it 'leaves a plantuml! fence shown inside a ~~~ fence alone' do
      markdown = "~~~text\n```plantuml!\nA -> B\n```\n~~~\n"
      expect(render(markdown)).to eq(markdown)
    end

    it 'leaves markers in indented code alone' do
      markdown = "Wrap it:\n\n    @startuml\n    A -> B\n    @enduml\n"
      expect(render(markdown)).to eq(markdown)
    end

    it 'leaves escaped markers in code as they are' do
      markdown = "```text\n\\@startuml\n```\n\n`\\@enduml`\n"
      expect(render(markdown)).to eq(markdown)
    end

    it 'still renders the diagrams around the code' do
      html = render("`@startuml` example:\n\n```text\n@enduml\n```\n\n@startuml\nA -> B\n@enduml\n")
      expect(Nokogiri::HTML5.fragment(html).css('img').size).to eq(1)
      expect(html).to include("`@startuml` example:\n\n```text\n@enduml\n```\n\n")
    end

    it 'renders a fence in a list item, indented as the item' do
      img = img("1. Steps:\n\n    ```plantuml!\n    A -> B\n      B -> C\n    ```\n")
      expect(decoded(img['src'])).to eq("@startuml\nA -> B\n  B -> C\n@enduml")
    end

    it 'renders a fence after a start marker that is never closed' do
      html = render("Type @startuml first.\n\n```plantuml!\nA -> B\n```\n")
      expect(html).to start_with('Type @startuml first.')
      expect(Nokogiri::HTML5.fragment(html).css('img').size).to eq(1)
    end

    it 'keeps indented lines after a blank line inside @startuml' do
      code = "package P {\n    class A\n\n    class B\n}"
      expect(decoded(img("@startuml\n#{code}\n@enduml\n")['src'])).to eq("@startuml\n#{code}\n@enduml")
    end
  end

  describe '~~~ fences' do
    it 'renders a ~~~plantuml! fence' do
      expect(decoded(img("~~~plantuml!\nA -> B\n~~~\n")['src'])).to eq("@startuml\nA -> B\n@enduml")
    end

    it 'is not closed by backticks' do
      expect(decoded(img("~~~plantuml!\nA\n```\nB\n~~~~\n")['src'])).to eq("@startuml\nA\n```\nB\n@enduml")
    end
  end

  describe 'blockquotes and alerts' do
    it 'renders a fence in a blockquote without the quote markers' do
      html = render("> ```plantuml!\n> A -> B\n>\n> B -> C\n> ```\n")
      expect(html).to start_with('> <img')
      expect(decoded(Nokogiri::HTML5.fragment(html).at('img')['src'])).to eq("@startuml\nA -> B\n\nB -> C\n@enduml")
    end

    it 'renders a fence in an alert' do
      html = markdown_to_html(render("> [!NOTE]\n> ```plantuml!\n> A -> B\n> ```\n"))
      img = Nokogiri::HTML5.fragment(html).at('blockquote img')
      expect(decoded(img['src'])).to eq("@startuml\nA -> B\n@enduml")
    end

    it 'renders @startuml in a nested blockquote' do
      img = img("> > @startuml\n> > A -> B\n> > @enduml\n")
      expect(decoded(img['src'])).to eq("@startuml\nA -> B\n@enduml")
    end

    it 'keeps an inlined svg of several lines inside the blockquote' do
      url = plantuml.get_url("@startuml\nA -> B\n@enduml")
      stub_http(url, body: "<svg width=\"1\">\n<g></g>\n</svg>", content_type: 'image/svg+xml')
      html = markdown_to_html(render("> ```plantuml!\n> A -> B\n> ```\n", 'mode' => 'pre-fetch'))
      expect(Nokogiri::HTML5.fragment(html).at('blockquote svg g')).not_to be_nil
    end
  end

  describe 'encoding' do
    it "matches PlantUML's own encoding of a known diagram" do
      expect(plantuml.get_url('Bob -> Alice : hello')).to eq('https://www.plantuml.com/plantuml/svg/SyfFKj2rKt3CoKnELR1Io4ZDoSa70000')
    end

    it 'round-trips CJK text and emoji' do
      code = "用户 -> 系统 : 你好 🚀\nnote right: こんにちは 👋"
      expect(decoded(img("```plantuml!\n#{code}\n```\n")['src'])).to eq("@startuml\n#{code}\n@enduml")
    end

    it 'keeps the hex encoding for a {hexcode} placeholder' do
      expect(plantuml('src' => 'https://k/{hexcode}').get_url('用')).to eq("https://k/~h#{'用'.unpack1('H*')}")
    end

    context 'with a diagram too long for a URL' do
      let(:code) do
        (1..1500).map { |i| "A#{i} -> B#{(i * 7919) % 10_007} : #{((i * 2_654_435_761) % 4_294_967_296).to_s(36)}" }.join("\n")
      end

      it 'warns once per diagram, suggesting local rendering' do
        log = logged { render("@startuml\n#{code}\n@enduml\n\n```plantuml!\n#{code}\n```\n") }
        expect(log.lines.size).to eq(1)
        expect(log).to match(/URL of \d{4,} characters.*pre-build/)
      end

      it 'does not warn for a short diagram' do
        expect(logged { render("@startuml\nA -> B\n@enduml\n") }).to be_empty
      end
    end
  end

  describe 'slow servers' do
    let(:markdown) { "@startuml\nA\n@enduml\n\n@startuml\nB\n@enduml\n\n@startuml\nC\n@enduml\n" }

    it 'uses the configured timeouts in pre-fetch mode' do
      stub_http(plantuml.get_url("@startuml\nA\n@enduml"), body: '<svg></svg>', content_type: 'image/svg+xml')
      render("@startuml\nA\n@enduml", 'mode' => 'pre-fetch', 'timeout' => { 'open' => 1, 'read' => 2 })
      expect(Net::HTTP).to have_received(:start).with(anything, anything, hash_including(open_timeout: 1, read_timeout: 2))
    end

    it 'tries an unreachable server once, then links the diagrams' do
      allow(Net::HTTP).to receive(:start).and_raise(Net::OpenTimeout, 'execution expired')
      html = nil
      log = logged { html = render(markdown, 'mode' => 'pre-fetch') }
      expect(Net::HTTP).to have_received(:start).once
      expect(log.lines.size).to eq(1)
      expect(Nokogiri::HTML5.fragment(html).css('img').size).to eq(3)
    end
  end

  describe 'accessibility' do
    it 'describes the image as a PlantUML diagram' do
      img = img("@startuml\nA -> B\n@enduml\n")
      expect([img['alt'], img['loading'], img['decoding']]).to eq(['PlantUML diagram', 'lazy', 'async'])
    end

    it "uses the diagram's title" do
      expect(img("@startuml\ntitle Checkout <flow> & \"more\"\nA -> B\n@enduml\n")['alt'])
        .to eq('Checkout <flow> & "more"')
    end

    it 'labels an inlined svg with the title' do
      url = plantuml.get_url("@startuml\ntitle Login\nA -> B\n@enduml")
      stub_http(url, body: '<svg></svg>', content_type: 'image/svg+xml')
      svg = Nokogiri::HTML5.fragment(render("@startuml\ntitle Login\nA -> B\n@enduml", 'mode' => 'pre-fetch')).at('svg')
      expect([svg['role'], svg['aria-label']]).to eq(%w[img Login])
    end
  end

  describe 'fetched svg' do
    it 'is inlined without scripts or event handlers' do
      url = plantuml.get_url("@startuml\nA\n@enduml")
      stub_http(url, body: '<svg onload="x()"><script>x()</script><a href="javascript:x()"><text>A</text></a></svg>',
                     content_type: 'image/svg+xml')
      html = render("@startuml\nA\n@enduml", 'mode' => 'pre-fetch')
      expect(html).not_to match(/onload|script/i)
      expect(Nokogiri::HTML5.fragment(html).at('text').text).to eq('A')
    end
  end
end
