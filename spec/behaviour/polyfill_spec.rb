# frozen_string_literal: true

# README "7. Markdown Polyfill".
RSpec.describe 'Markdown polyfill (README)' do
  describe 'Escape Ordered List' do
    let(:doc) do
      render_page(<<~MD)
        Normal:

        1. List item Apple.
        3. List item Banana.
        10. List item Cafe.

        Escaped:

        \\1. List item Apple.
        \\3. List item Banana.
        \\10. List item Cafe.
      MD
    end

    # Visible text without the invisible separator the polyfill inserts.
    def visible(node)
      squish(node).delete("⁣")
    end

    it 'renumbers a normal ordered list' do
      expect(doc.css('ol li').map { |li| visible(li) })
        .to eq(['List item Apple.', 'List item Banana.', 'List item Cafe.'])
    end

    it 'renders only the unescaped list as a list' do
      expect(doc.css('ol').size).to eq(1)
    end

    it 'keeps the original numbers of an escaped list' do
      escaped = doc.css('p').last
      expect(visible(escaped)).to eq('1. List item Apple. 3. List item Banana. 10. List item Cafe.')
    end

    it 'does not show the escaping backslash' do
      expect(doc.css('p').last.text).not_to include('\\')
    end
  end
end
