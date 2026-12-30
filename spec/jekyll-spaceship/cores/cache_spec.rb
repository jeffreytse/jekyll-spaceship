# frozen_string_literal: true

require 'spec_helper'
require 'tmpdir'

RSpec.describe Jekyll::Spaceship::Cache do
  let(:store) { Jekyll::Spaceship::Config.class_variable_get(:@@store) }

  around do |example|
    jekyll_cache_dir = Jekyll::Cache.cache_dir if defined?(Jekyll::Cache)
    example.run
  ensure
    Jekyll::Cache.cache_dir = jekyll_cache_dir if defined?(Jekyll::Cache)
    store.delete('cache')
  end

  describe '.fetch' do
    it 'yields on a miss and returns the value' do
      expect(described_class.fetch('k') { 'v' }).to eq('v')
    end

    it 'returns the cached value on a hit without yielding' do
      described_class.fetch('k') { 'v' }
      expect { |b| described_class.fetch('k', &b) }.not_to yield_control
      expect(described_class.fetch('k') { 'other' }).to eq('v')
    end

    it 'does not cache nil, so a failed fetch is retried' do
      described_class.fetch('k') { nil }
      expect(described_class.fetch('k') { 'v' }).to eq('v')
    end

    it 'always yields when the cache is disabled' do
      store['cache'] = false
      described_class.fetch('k') { 'v' }
      expect(described_class.fetch('k') { 'other' }).to eq('other')
    end
  end

  describe '.clear' do
    it 'forgets cached values' do
      described_class.fetch('k') { 'v' }
      described_class.clear
      expect(described_class.fetch('k') { 'other' }).to eq('other')
    end
  end

  describe '.fingerprint' do
    site = Struct.new(:config)

    it 'ignores the order of config keys' do
      a = site.new({ 'x' => 1, 'k' => { 'a' => 1, 'b' => [2, { 'c' => 3, 'd' => 4 }] } })
      b = site.new({ 'k' => { 'b' => [2, { 'd' => 4, 'c' => 3 }], 'a' => 1 }, 'x' => 1 })
      expect(described_class.fingerprint(a)).to eq(described_class.fingerprint(b))
    end

    it 'changes with the config' do
      expect(described_class.fingerprint(site.new({ 'x' => 1 })))
        .not_to eq(described_class.fingerprint(site.new({ 'x' => 2 })))
    end
  end

  describe 'the plugin digest' do
    def digest_with(changes)
      described_class.class_variable_set(:@@plugin_digest, nil)
      allow(File).to receive(:binread).and_call_original
      changes.each { |name, text| allow(File).to receive(:binread).with(end_with(name)).and_return(text) }
      described_class.send(:plugin_digest)
    ensure
      described_class.class_variable_set(:@@plugin_digest, nil)
    end

    it 'changes with every file of the plugin that can end up in a page, its scripts too' do
      script = Dir[File.expand_path('../../../lib/**/*.js', __dir__)]
      expect(script).not_to be_empty
      expect(digest_with('more.js' => 'a')).not_to eq(digest_with('more.js' => 'b'))
      expect(digest_with('seo.rb' => 'a')).not_to eq(digest_with('seo.rb' => 'b'))
    end
  end

  describe '.page_key' do
    page = Struct.new(:site, :path, :url_placeholders, :data)

    let(:dependency) do
      Class.new do
        attr_accessor :value

        def cache_dependency(_page, _event)
          value
        end
      end.new
    end
    let(:item) { page.new(Struct.new(:config).new({}), 'a.md', { output_ext: '.html' }, {}) }

    before do
      allow(Jekyll::Spaceship::Manager).to receive(:processors).and_return([Object.new, dependency])
    end

    it "changes with a processor's cache dependency" do
      dependency.value = 'images-1'
      first = described_class.page_key(item, :post_render, 'html')
      dependency.value = 'images-2'
      expect(described_class.page_key(item, :post_render, 'html')).not_to eq(first)
    end

    it 'ignores a dependency that is nil' do
      dependency.value = nil
      without = described_class.page_key(item, :post_render, 'html')
      allow(Jekyll::Spaceship::Manager).to receive(:processors).and_return([])
      expect(described_class.page_key(item, :post_render, 'html')).to eq(without)
    end
  end

  context 'with a Jekyll disk cache directory', if: defined?(Jekyll::Cache) do
    let(:site) { Struct.new(:config).new({}) }
    let(:pack) { File.join(Jekyll::Cache.cache_dir, 'Jekyll--Spaceship', 'pack.marshal') }

    around do |example|
      Dir.mktmpdir do |dir|
        Jekyll::Cache.cache_dir = dir
        described_class.send(:reset_memory)
        example.run
      end
    end

    # what a new process would see
    def new_process
      described_class.send(:reset_memory)
    end

    it 'keeps every entry in one pack file across processes' do
      described_class.fetch('page:a') { 'A' }
      described_class.fetch('img:b') { 'B' }
      described_class.flush(site)
      expect(Dir.glob(File.join(Jekyll::Cache.cache_dir, '**', '*')).select { |f| File.file?(f) })
        .to eq([pack])

      new_process
      expect { |b| described_class.fetch('page:a', &b) }.not_to yield_control
      expect(described_class.fetch('img:b') { 'other' }).to eq('B')
    end

    it 'does not rewrite the pack when nothing changed' do
      described_class.fetch('page:a') { 'A' }
      described_class.flush(site)
      new_process
      described_class.start_build
      described_class.fetch('page:a') { 'A' }
      expect(File).not_to receive(:binwrite)
      described_class.flush(site)
    end

    it 'drops pages no page used in a full build, keeping fetched diagrams' do
      described_class.fetch('page:old') { 'old' }
      described_class.fetch('img:diagram') { 'svg' }
      described_class.flush(site)

      new_process
      described_class.start_build
      described_class.fetch('page:new') { 'new' }
      described_class.flush(site)

      new_process
      expect(described_class.fetch('page:old') { 'missed' }).to eq('missed')
      expect(described_class.fetch('img:diagram') { 'missed' }).to eq('svg')
      expect(described_class.fetch('page:new') { 'missed' }).to eq('new')
    end

    it 'keeps unused pages after an incremental build' do
      described_class.fetch('page:old') { 'old' }
      described_class.flush(site)

      new_process
      described_class.start_build
      described_class.fetch('page:new') { 'new' }
      described_class.flush(Struct.new(:config).new({ 'incremental' => true }))

      new_process
      expect(described_class.fetch('page:old') { 'missed' }).to eq('old')
    end

    it 'starts over from an unreadable pack' do
      FileUtils.mkdir_p(File.dirname(pack))
      File.binwrite(pack, 'not a marshal dump')
      expect(described_class.fetch('page:a') { 'A' }).to eq('A')
    end

    it 'ignores a pack that does not hold entries' do
      FileUtils.mkdir_p(File.dirname(pack))
      File.binwrite(pack, Marshal.dump(%w[not a hash]))
      expect(described_class.fetch('page:a') { 'A' }).to eq('A')
    end

    it 'logs instead of failing the build when the pack cannot be written' do
      described_class.fetch('page:a') { 'A' }
      allow(File).to receive(:binwrite).and_raise(Errno::ENOSPC)
      expect(logged { described_class.flush(site) }).to match(/cache not saved/)
    end

    it 'writes the pack again after Jekyll deleted its cache directory' do
      described_class.fetch('page:a') { 'A' }
      described_class.flush(site)
      FileUtils.rm_rf(File.dirname(pack))
      described_class.start_build
      described_class.fetch('page:a') { 'A' }
      described_class.flush(site)
      expect(File.file?(pack)).to be true
    end

    it 'deletes the pack on clear' do
      described_class.fetch('page:a') { 'A' }
      described_class.flush(site)
      described_class.clear
      expect(File.exist?(pack)).to be false
    end
  end

  context 'without a Jekyll disk cache directory' do
    it 'caches in memory' do
      Jekyll::Cache.cache_dir = nil if defined?(Jekyll::Cache)
      described_class.fetch('k') { 'v' }
      expect(described_class.fetch('k') { 'other' }).to eq('v')
    end
  end
end
