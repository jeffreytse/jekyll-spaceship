# frozen_string_literal: true

RSpec.describe Jekyll::Spaceship::Manager do
  # Minimal stand-in for a Jekyll page: only what Manager touches.
  let(:page_class) { Struct.new(:output, :path, :url_placeholders) }

  def page(output = '<!DOCTYPE html><html><body><p>x</p></body></html>')
    page_class.new(output, '/site/index.md', { output_ext: '.html' })
  end

  describe '.hook' do
    # Jekyll::Hooks and Manager's hook table are global: snapshot them and
    # put them back so the hooks registered here never fire in other specs.
    around do |example|
      registry = Jekyll::Hooks.instance_variable_get(:@registry)
      saved_registry = registry.transform_values { |events| events.transform_values(&:dup) }
      saved_hooks = described_class.class_variable_get(:@@_hooks)
      described_class.class_variable_set(:@@_hooks, {})
      example.run
    ensure
      registry.replace(saved_registry)
      described_class.class_variable_set(:@@_hooks, saved_hooks)
    end

    def registered?(container, event)
      described_class.class_variable_get(:@@_hooks).key?(:"#{container}_#{event}")
    end

    it 'registers post events that have no pre counterpart' do
      expect { described_class.hook(:site, :post_write) }.not_to raise_error
      expect(registered?(:site, :post_write)).to be true
      expect(registered?(:site, :pre_write)).to be false
    end

    it 'adds the pre event for render events' do
      described_class.hook(:documents, :post_render)
      expect(registered?(:documents, :pre_render)).to be true
    end
  end

  describe '.add' do
    around do |example|
      saved = described_class.class_variable_get(:@@_processors)
      described_class.class_variable_set(:@@_processors, [])
      example.run
    ensure
      described_class.class_variable_set(:@@_processors, saved)
    end

    # processors of the same priority run in the order they are listed in
    # _config.yml, every build, not in whatever order an unstable sort leaves
    it 'keeps processors of the same priority in the order they were added' do
      Jekyll::Spaceship::Config.short_names.each { |name| Jekyll::Spaceship::Register.use(name) }
      added = described_class.class_variable_get(:@@_processors).map(&:class)
      expect(added.size).to be > 8 # an unstable sort reorders lists of this size
      described_class.class_variable_set(:@@_processors, [])
      added.each { |klass| described_class.add(klass.new) }
      expected = added.each_with_index.sort_by { |klass, index| [-klass.new.priority, index] }.map(&:first)
      expect(described_class.class_variable_get(:@@_processors).map(&:class)).to eq(expected)
    end

    it 'puts higher priorities first' do
      %w[element tabs table].each { |name| Jekyll::Spaceship::Register.use(name) }
      described_class.class_variable_set(:@@_processors, [])
      %w[ElementProcessor TableProcessor TabsProcessor].each do |name|
        described_class.add(Jekyll::Spaceship.const_get(name).new)
      end
      expect(described_class.class_variable_get(:@@_processors).map(&:priority))
        .to eq(described_class.class_variable_get(:@@_processors).map(&:priority).sort.reverse)
    end
  end

  describe 'page state' do
    let(:a) { page }
    let(:b) { page }

    # stand-in pages have no site to build a cache key from, and no
    # processors should run on them
    before { Jekyll::Spaceship::Config.class_variable_get(:@@store)['cache'] = false }

    around do |example|
      saved = described_class.class_variable_get(:@@_processors)
      described_class.class_variable_set(:@@_processors, [])
      example.run
    ensure
      described_class.class_variable_set(:@@_processors, saved)
    end

    it 'is kept per page and per processor' do
      described_class.page_state(a, 'P')['k'] = 1
      expect(described_class.page_state(a, 'P')).to eq('k' => 1)
      expect(described_class.page_state(b, 'P')).to eq({})
      expect(described_class.page_state(a, 'Q')).to eq({})
    end

    it 'is released once the page is rendered' do
      described_class.page_state(a, 'P')['k'] = 1
      described_class.dispatch(a, :pages, :post_render)
      expect(described_class.page_state(a, 'P')).to eq({})
    end

    it 'is kept between the markdown and html stages' do
      p = page_class.new('x', '/site/index.md', { output_ext: '.html' })
      p.define_singleton_method(:content) { 'x' }
      described_class.page_state(p, 'P')['k'] = 1
      described_class.dispatch(p, :pages, :pre_render)
      expect(described_class.page_state(p, 'P')).to eq('k' => 1)
    end
  end

  describe 'processor errors' do
    let(:failing) do
      Class.new(Jekyll::Spaceship::Processor) do
        def self.name
          'Jekyll::Spaceship::BrokenProcessor'
        end

        def on_handle_html_document(_doc)
          raise ArgumentError, 'boom'
        end
      end.new
    end

    around do |example|
      saved = described_class.class_variable_get(:@@_processors)
      described_class.class_variable_set(:@@_processors, [failing])
      example.run
    ensure
      described_class.class_variable_set(:@@_processors, saved)
    end

    before { Jekyll::Spaceship::Config.class_variable_get(:@@store)['cache'] = false }

    it 'names the processor and the page, keeping the original error' do
      expect { described_class.dispatch(page, :pages, :post_render) }
        .to raise_error(Jekyll::Spaceship::ProcessorError,
                        'BrokenProcessor failed on /site/index.md: boom') { |e|
          expect(e.cause).to be_a(ArgumentError)
        }
    end

    it 'does not wrap an error twice' do
      error = Jekyll::Spaceship::ProcessorError.new('inner')
      expect { described_class.with_context(failing, page) { raise error } }
        .to raise_error(error)
    end

    it 'names pages by their path relative to the site' do
      doc = Struct.new(:relative_path).new('_posts/a.md')
      expect(described_class.describe(doc)).to eq('_posts/a.md')
      expect(described_class.describe(:other)).to eq('other')
    end

    it 'names the site for site level hooks' do
      site = Jekyll::Site.allocate
      allow(failing).to receive(:dispatch).and_raise(ArgumentError, 'boom')
      expect { described_class.dispatch(site, :site, :post_write) }
        .to raise_error(Jekyll::Spaceship::ProcessorError, /failed on the site: boom/)
    end
  end

  describe '.document' do
    it 'parses the page output' do
      expect(described_class.document(page).at('p').text).to eq('x')
    end

    it 'returns the cached document for the same page and output' do
      p = page
      expect(described_class.document(p)).to equal(described_class.document(p))
    end

    it 're-parses when the page output was replaced' do
      p = page
      first = described_class.document(p)
      p.output = '<p>y</p>'
      expect(described_class.document(p)).not_to equal(first)
    end

    it 're-parses for a different page' do
      first = described_class.document(page)
      expect(described_class.document(page)).not_to equal(first)
    end

    it 'parses layoutless output as a fragment' do
      expect(described_class.document(page('<p>x</p>'))).to be_a(Nokogiri::XML::DocumentFragment)
    end
  end

  describe '.flush_document' do
    it 'leaves the output untouched when the document was not modified' do
      p = page
      original = p.output
      described_class.document(p).at('p').content = 'changed'
      described_class.flush_document(p)
      expect(p.output).to equal(original)
    end

    it 'writes the document back after touch_document' do
      p = page('<p>x</p>')
      described_class.document(p).at('p').content = 'changed'
      described_class.touch_document(p)
      described_class.flush_document(p)
      expect(p.output).to eq('<p>changed</p>')
    end

    it 'keeps the cached document valid after flushing' do
      p = page('<p>x</p>')
      doc = described_class.document(p)
      described_class.touch_document(p)
      described_class.flush_document(p)
      expect(described_class.document(p)).to equal(doc)
    end

    it 'ignores touches for other pages' do
      p = page('<p>x</p>')
      described_class.document(p)
      described_class.touch_document(page)
      described_class.flush_document(p)
      expect(p.output).to eq('<p>x</p>')
    end
  end

  describe '.ext' do
    it 'returns the source file extension' do
      expect(described_class.ext(page)).to eq('.md')
    end

    it 'returns nil for objects without a path' do
      expect(described_class.ext(Object.new)).to be_nil
    end
  end

  describe '.output_ext' do
    it 'returns the output extension' do
      expect(described_class.output_ext(page)).to eq('.html')
    end

    it 'returns nil for objects without url placeholders' do
      expect(described_class.output_ext(Object.new)).to be_nil
    end
  end
end
