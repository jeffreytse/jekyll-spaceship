# frozen_string_literal: true

# README "7. Markdown Polyfill".
RSpec.describe 'Markdown polyfill (README)' do
  describe '7.1 Escape Ordered List' do
    let(:html) do
      render_page_html(<<~MD)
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
    let(:doc) { Nokogiri::HTML5(html) }

    it 'renders the html the README shows' do
      expect(doc.at('body').children.select(&:element?).map(&:to_html).join("\n").gsub(/\n\s+</, "\n<"))
        .to eq(<<~HTML.strip)
          <p>Normal:</p>
          <ol>
          <li>List item Apple.</li>
          <li>List item Banana.</li>
          <li>List item Cafe.</li>
          </ol>
          <p>Escaped:</p>
          <p>1. List item Apple.</p>
          <p>3. List item Banana.</p>
          <p>10. List item Cafe.</p>
        HTML
    end

    it 'leaves nothing invisible in the text' do
      expect(html).not_to include("\u2063", '&#8291;')
    end

    it 'does not show the escaping backslash' do
      expect(doc.css('p').map(&:text).join).not_to include('\\')
    end

    it "is the same as writing kramdown's own escape" do
      own = render_page_html("1\\. List item Apple.\n\n3\\. List item Banana.\n\n10\\. List item Cafe.\n")
      expect(Nokogiri::HTML5(own).css('p').map(&:to_html)).to eq(doc.css('p').to_a.last(3).map(&:to_html))
    end

    it 'leaves paths and code alone' do
      text = 'C:\\dir\\2.txt and \\1.foo'
      expect(render_page(text).at('p').text).to eq(text)
    end
  end

  describe '7.2 Highlight' do
    it 'renders the html the README shows' do
      html = render_page_html(<<~MD)
        Remember: ==the meeting moved to Friday==, and ==**bring** the [slides](/slides)==.
      MD
      expect(html.strip).to eq(
        '<p>Remember: <mark>the meeting moved to Friday</mark>, and <mark><strong>bring</strong> ' \
        'the <a href="/slides">slides</a></mark>.</p>'
      )
    end

    it 'never highlights math' do
      expect(render_page('$a==b$ and $c==d$').css('mark')).to be_empty
    end
  end
end
