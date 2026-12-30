# frozen_string_literal: true

RSpec.describe Jekyll::Spaceship::Config do
  describe '.deep_merge' do
    it 'merges nested hashes' do
      result = described_class.deep_merge(
        { 'a' => { 'b' => 1, 'c' => 2 } },
        { 'a' => { 'c' => 3 } }
      )
      expect(result).to eq('a' => { 'b' => 1, 'c' => 3 })
    end

    it 'replaces arrays instead of concatenating them' do
      result = described_class.deep_merge({ 'a' => [1, 2] }, { 'a' => [3] })
      expect(result).to eq('a' => [3])
    end

    it 'keeps the default when the override is nil' do
      result = described_class.deep_merge({ 'a' => 1 }, { 'a' => nil })
      expect(result).to eq('a' => 1)
    end

    it 'treats a nil override hash as empty' do
      expect(described_class.deep_merge({ 'a' => 1 }, nil)).to eq('a' => 1)
    end

    it 'does not mutate its arguments' do
      first = { 'a' => { 'b' => 1 } }
      described_class.deep_merge(first, { 'a' => { 'b' => 2 } })
      expect(first).to eq('a' => { 'b' => 1 })
    end
  end

  describe '.deep_dig' do
    it 'finds a key at any depth' do
      data = { 'a' => { 'b' => [{ 'c' => 42 }] } }
      expect(described_class.deep_dig(data, 'c')).to eq(42)
    end

    it 'returns nil when the key is missing' do
      expect(described_class.deep_dig({ 'a' => 1 }, 'z')).to be_nil
    end
  end

  describe '.processors' do
    let(:defaults) { described_class::DEFAULT_CONFIG['processors'] }

    it 'expands `defaults` into the default processors, in place' do
      expect(described_class.processors(%w[defaults sitemap-processor]))
        .to eq(defaults + ['sitemap-processor'])
      expect(described_class.processors(%w[search-processor defaults]))
        .to eq(['search-processor'] + defaults)
    end

    it 'keeps a list without `defaults` as it is' do
      expect(described_class.processors(%w[table-processor emoji-processor]))
        .to eq(%w[table-processor emoji-processor])
    end

    it 'lists a processor once, however it is named' do
      expect(described_class.processors(%w[defaults table-processor Table seo-processor seo]))
        .to eq(defaults + ['seo-processor'])
    end

    it 'treats a missing list as the defaults' do
      expect(described_class.processors(nil)).to eq(defaults)
    end
  end

  describe '.sections' do
    it 'reads a processor\'s settings under its short name' do
      config = described_class.sections('sitemap' => { 'split' => 'sections' })
      expect(config).to eq('sitemap-processor' => { 'split' => 'sections' })
    end

    it 'keeps settings under the full name' do
      config = described_class.sections('sitemap-processor' => { 'split' => 'sections' })
      expect(config).to eq('sitemap-processor' => { 'split' => 'sections' })
    end

    it 'merges both names once, the short one winning, and warns' do
      expect(Jekyll.logger).to receive(:warn)
        .with('Jekyll Spaceship:', /both `feed` and `feed-processor` in _config.yml/).once
      config = described_class.sections(
        'feed-processor' => { 'safe' => true, 'groups' => 'tags' },
        'feed' => { 'safe' => false }
      )
      expect(config).to eq('feed-processor' => { 'safe' => false, 'groups' => 'tags' })
    end

    it 'leaves other keys alone' do
      config = { 'processors' => %w[defaults seo], 'cache' => false, 'parallel' => 2 }
      expect(described_class.sections(config)).to eq(config)
    end
  end

  describe '.use_processors' do
    it 'warns once about a processor that does not exist' do
      allow(Jekyll::Spaceship::Register).to receive(:use).and_return(true)
      allow(Jekyll::Spaceship::Register).to receive(:use).with('sitemap-procesor').and_return(false)
      expect(Jekyll.logger).to receive(:warn)
        .with('Jekyll Spaceship:', /unknown processor `sitemap-procesor` in _config.yml is ignored/).once
      described_class.use_processors('processors' => %w[defaults sitemap-procesor])
    end
  end

  describe 'DEFAULT_CONFIG' do
    it 'enables the built-in processors' do
      expect(described_class::DEFAULT_CONFIG['processors']).to include(
        'table-processor', 'mathjax-processor', 'plantuml-processor',
        'mermaid-processor', 'polyfill-processor', 'media-processor',
        'emoji-processor', 'element-processor', 'alert-processor',
        'code-processor',
        'tabs-processor', 'figure-processor', 'paginate-processor'
      )
    end
  end
end
