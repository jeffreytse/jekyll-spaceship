# frozen_string_literal: true

RSpec.describe Jekyll::Spaceship::Type do
  describe '.html?' do
    it 'accepts html extensions' do
      expect(%w(.html .htm .xhtml).map { |e| described_class.html?(e) }).to all(be true)
    end

    it 'rejects other extensions' do
      expect(%w(.md .css .xml).map { |e| described_class.html?(e) }).to all(be false)
    end

    it 'rejects nil' do
      expect(described_class.html?(nil)).to be false
    end
  end

  describe '.markdown?' do
    it 'accepts markdown extensions' do
      expect(described_class.markdown?('.md')).to be true
      expect(described_class.markdown?('.markdown')).to be true
    end

    it 'rejects html' do
      expect(described_class.markdown?('.html')).to be false
    end
  end

  describe '.css?' do
    it 'accepts css and scss' do
      expect(described_class.css?('.css')).to be true
      expect(described_class.css?('.scss')).to be true
    end
  end

  describe '.html_block_type' do
    it 'maps text/markdown script blocks to markdown' do
      expect(described_class.html_block_type('text/markdown')).to eq('markdown')
    end

    it 'ignores other script types' do
      expect(described_class.html_block_type('text/javascript')).to be_nil
    end
  end
end
