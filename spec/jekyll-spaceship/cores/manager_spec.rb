# frozen_string_literal: true

RSpec.describe Jekyll::Spaceship::Manager do
  # Minimal stand-in for a Jekyll page: only what Manager touches.
  let(:page_class) { Struct.new(:output, :path, :url_placeholders) }

  def page(output = '<!DOCTYPE html><html><body><p>x</p></body></html>')
    page_class.new(output, '/site/index.md', { output_ext: '.html' })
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
