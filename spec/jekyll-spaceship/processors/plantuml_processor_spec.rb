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
        expect(html).to eq('<svg class="plantuml" width="10"><text>\\n</text></svg>')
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
          expect(html).to eq('<svg class="plantuml">error</svg>')
        end
      end

      context 'when plantuml fails otherwise' do
        let(:status) { instance_double(Process::Status, success?: false, exitstatus: 1) }
        let(:stderr) { "Exception in thread main\n" }

        it "warns with plantuml's message and falls back to the server" do
          stub_http(plantuml.get_url(code), body: '<svg width="1"></svg>', content_type: 'image/svg+xml')
          html = nil
          expect(logged { html, = local(markdown, mode) }).to match(/plantuml failed: Exception in thread main/)
          expect(html).to eq('<svg class="plantuml" width="1"></svg>')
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
end
