# frozen_string_literal: true

# Hides what kramdown doesn't read as markdown (code, raw html, comments,
# link destinations) from a pass over the text, then puts it back.
RSpec.describe Jekyll::Spaceship::MarkdownText do
  # Upcases what the pass sees: hidden parts keep their case
  def pass(content, **options)
    described_class.new(content, **options).escape(&:upcase)
  end

  describe 'with characters of more than one byte' do
    it 'hides indented code after them' do
      content = "♜ text\n\n    code ♛\n\nafter\n"
      expect(pass(content)).to eq("♜ TEXT\n\n    code ♛\n\nAFTER\n")
    end

    it 'hides an html comment after them' do
      content = "♜ ♝\n\n<!-- keep ♛ -->\n\ntext\n"
      expect(pass(content)).to eq("♜ ♝\n\n<!-- keep ♛ -->\n\nTEXT\n")
    end

    it 'hides a raw html block after them' do
      content = "♜ ♝\n\n<div>\nkeep ♛ me\n</div>\n\ntext\n"
      expect(pass(content)).to eq("♜ ♝\n\n<div>\nkeep ♛ me\n</div>\n\nTEXT\n")
    end

    it 'hides an unclosed raw html block to the end' do
      content = "♜ ♝\n\n<div>\nkeep ♛ me\n"
      expect(pass(content)).to eq(content)
    end

    it 'hides a link reference definition after them' do
      content = "♜ ♝\n\n[ref ♛]: https://example.com/a\n\ntext\n"
      expect(pass(content)).to eq("♜ ♝\n\n[ref ♛]: https://example.com/a\n\nTEXT\n")
    end

    it 'keeps the text UTF-8' do
      expect(pass("♜ a\n\n<div>\nb\n</div>\n").encoding).to eq(Encoding::UTF_8)
    end
  end
end
