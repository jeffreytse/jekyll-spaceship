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
