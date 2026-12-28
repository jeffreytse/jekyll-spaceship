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

  context 'with a Jekyll disk cache directory', if: defined?(Jekyll::Cache) do
    it 'persists values to disk across processes' do
      Dir.mktmpdir do |dir|
        Jekyll::Cache.cache_dir = dir
        described_class.fetch('k') { 'v' }
        expect(Dir.glob(File.join(dir, '**', '*')).select { |f| File.file?(f) }).not_to be_empty

        # A new process starts with an empty in-memory cache.
        Jekyll::Cache.base_cache.clear
        expect { |b| described_class.fetch('k', &b) }.not_to yield_control
        expect(described_class.fetch('k') { 'other' }).to eq('v')
      end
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
