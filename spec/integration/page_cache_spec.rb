# frozen_string_literal: true

RSpec.describe 'caching processed pages between builds' do
  include SiteHelpers

  page = "---\nlayout: default\n---\nHi :smile:\n\n| a | b |\n|---|---|\n| 1 ||\n"

  # Count HTML-stage processor runs during a block.
  def emoji_runs
    count = 0
    allow_any_instance_of(Jekyll::Spaceship::EmojiProcessor)
      .to receive(:on_handle_html_document).and_wrap_original do |m, *args|
        count += 1
        m.call(*args)
      end
    yield
    count
  end

  def table_markdown_runs
    count = 0
    allow_any_instance_of(Jekyll::Spaceship::TableProcessor)
      .to receive(:on_handle_markdown).and_wrap_original do |m, *args|
        count += 1
        m.call(*args)
      end
    yield
    count
  end

  # Jekyll clears all of its caches (its own markdown cache included) when
  # its config snapshot changes, which can happen on the first rebuild in a
  # process. These examples test this plugin's cache, so they keep Jekyll's
  # caches across in-process rebuilds; a new process keeps them anyway.
  before do
    allow(Jekyll::Cache).to receive(:clear_if_config_changed) if defined?(Jekyll::Cache)
  end

  after { @built&.cleanup }
  after(:all) { Jekyll::Spaceship::Manager.class_variable_set(:@@_processors, []) }

  it 'skips the processors for unchanged pages and keeps the output' do
    @built = build_site({ 'index.md' => page, 'other.md' => page })
    first = @built.output('index.html')

    runs = emoji_runs { @built.site.process }

    expect(runs).to eq(0)
    expect(@built.output('index.html')).to eq(first)
    expect(@built.html('index.html').css('span.emoji').size).to eq(1)
  end

  it 'processes a page again once its content changes' do
    @built = build_site({ 'index.md' => page, 'other.md' => page })
    File.write(File.join(@built.dir, 'index.md'), page.sub('Hi', 'Hello :tada:'))

    runs = emoji_runs { @built.site.process }

    expect(runs).to eq(1)
    expect(@built.html('index.html').css('span.emoji').size).to eq(2)
  end

  it 'processes pages again when the layout changes their output' do
    @built = build_site({ 'index.md' => page })
    layout = File.join(@built.dir, '_layouts', 'default.html')
    File.write(layout, File.read(layout).sub('<body>', '<body><p>Hi :rocket:</p>'))

    runs = emoji_runs { @built.site.process }

    expect(runs).to eq(1)
    expect(@built.html('index.html').css('span.emoji').size).to eq(2)
  end

  it 'restores table attribute list definitions from a cached markdown stage' do
    table = "---\nlayout: default\n---\n{:hot: .hot}\n\n| a |\n|---|\n| 1 {: hot} |\n"
    @built = build_site({ 'index.md' => table })
    expect(@built.html('index.html').at('td.hot')).not_to be_nil

    # another page leaves different definitions behind
    File.write(File.join(@built.dir, 'zz.md'), "---\n---\n{:cold: .cold}\n\n| b |\n|---|\n| 2 |\n")
    # the markdown is unchanged, the layout (so the HTML input) is not
    layout = File.join(@built.dir, '_layouts', 'default.html')
    File.write(layout, File.read(layout).sub('<body>', '<body><hr>'))

    runs = table_markdown_runs { @built.site.process }

    expect(runs).to eq(1) # only the new page
    expect(@built.html('index.html').at('td.hot')).not_to be_nil
  end

  it 'handles markdown tables in pages restored from the cache' do
    @built = build_site({ 'index.md' => page })
    first = @built.output('index.html')

    @built.site.process

    expect(@built.output('index.html')).to eq(first)
    expect(@built.html('index.html').at('td')['colspan']).to eq('2')
    expect(first).not_to include('data-spaceship-table')
  end

  it 'runs the processors every time when the cache is disabled' do
    config = { 'jekyll-spaceship' => { 'cache' => false } }
    @built = build_site({ 'index.md' => page }, config: config)

    runs = emoji_runs { @built.site.process }

    expect(runs).to eq(1)
  end

  context 'with the Jekyll disk cache', if: defined?(Jekyll::Cache) do
    # real Jekyll cache invalidation, as in separate `jekyll build` runs
    before { allow(Jekyll::Cache).to receive(:clear_if_config_changed).and_call_original }

    it 'reuses pages processed by an earlier process' do
      @built = build_site({ 'index.md' => page })
      first = @built.output('index.html')
      FileUtils.rm_rf(File.join(@built.dir, '_site'))

      # a new process: fresh site object, empty in-memory caches
      Jekyll::Cache.base_cache.clear
      Jekyll::Spaceship::Cache.send(:reset_memory)
      runs = emoji_runs { new_site(@built.dir).process }

      expect(runs).to eq(0)
      expect(@built.output('index.html')).to eq(first)
    end
  end
end
