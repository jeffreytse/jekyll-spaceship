# frozen_string_literal: true

RSpec.describe 'processing pages in parallel' do
  include SiteHelpers

  # pages using every html stage: tables, math, emoji, media, a markdown
  # block, and one page no processor applies to
  def pages(count)
    files = {}
    count.times do |i|
      files["p#{i}.md"] = <<~MD
        ---
        layout: default
        title: Page #{i}
        ---
        Page #{i} :smile: with $x^#{i}$ math.

        | a | b |
        |---|---|
        | #{i} ||

        ![video](https://www.youtube.com/watch?v=dQw4w9WgXcQ)

        <script type="text/markdown">
        | c |
        |---|
        | #{i} |
        </script>
      MD
    end
    files['quiet.md'] = "---\nlayout: default\n---\nJust text.\n"
    files
  end

  def outputs(built)
    Dir.glob(File.join(built.dir, '_site', '*.html')).sort.to_h do |path|
      [File.basename(path), File.read(path)]
    end
  end

  def build(files, parallel, cache: false)
    build_site(files, config: { 'jekyll-spaceship' => { 'parallel' => parallel, 'cache' => cache } })
  end

  before do
    allow(Jekyll::Cache).to receive(:clear_if_config_changed) if defined?(Jekyll::Cache)
  end

  after(:all) { Jekyll::Spaceship::Manager.class_variable_set(:@@_processors, []) }

  it 'builds the same site as a serial build' do
    files = pages(24) # 25 pages: enough for 3 workers
    serial = build(files, false)
    allow(Process).to receive(:fork).and_call_original
    parallel = build(files, 3)
    expect(Process).to have_received(:fork).exactly(3).times
    expect(outputs(parallel)).to eq(outputs(serial))
    expect(outputs(parallel)['p7.html']).to include('<span class="emoji"')
  ensure
    serial&.cleanup
    parallel&.cleanup
  end

  it 'processes a few pages without forking' do
    allow(Process).to receive(:fork).and_call_original
    built = build(pages(2), 4)
    expect(Process).not_to have_received(:fork)
    expect(built.output('p1.html')).to include('<span class="emoji"')
  ensure
    built&.cleanup
  end

  it 'names the page a worker failed on' do
    allow_any_instance_of(Jekyll::Spaceship::EmojiProcessor)
      .to receive(:on_handle_html_document).and_raise('boom')
    allow(Process).to receive(:fork).and_call_original
    expect { build(pages(20), 2) }
      .to raise_error(Jekyll::Spaceship::ProcessorError, /EmojiProcessor failed on p\d+\.md: boom/)
    expect(Process).to have_received(:fork).twice
  end

  it 'reports page state a worker cannot send back' do
    allow_any_instance_of(Jekyll::Spaceship::EmojiProcessor)
      .to receive(:on_handle_html_document).and_wrap_original do |original, doc|
        original.receiver.page_state['io'] = $stdout
        original.call(doc)
      end
    expect { build(pages(20), 2) }
      .to raise_error(Jekyll::Spaceship::ProcessorError, /parallel worker failed: TypeError/)
  end

  it 'keeps what processors learnt about the page in a worker' do
    allow(Process).to receive(:fork).and_call_original
    built = build(pages(20), 2)
    expect(Process).to have_received(:fork).twice
    emoji = Jekyll::Spaceship::Manager.class_variable_get(:@@_processors)
      .find { |p| p.is_a?(Jekyll::Spaceship::EmojiProcessor) }
    expect(emoji.instance_variable_get(:@handled_files).keys).to include('p0.md', 'p19.md')
  ensure
    built&.cleanup
  end

  it 'reuses pages cached by a parallel build' do
    built = build(pages(20), 2, cache: true)
    first = outputs(built)
    allow(Process).to receive(:fork).and_call_original
    built.site.process
    expect(Process).not_to have_received(:fork)
    expect(outputs(built)).to eq(first)
  ensure
    built&.cleanup
  end
end
