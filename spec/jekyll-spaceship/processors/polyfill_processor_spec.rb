# frozen_string_literal: true

RSpec.describe Jekyll::Spaceship::PolyfillProcessor do
  subject(:processor) { described_class.new }

  def polyfill(markdown)
    processor.on_handle_markdown(markdown)
  end

  describe 'escaped ordered list' do
    it 'replaces the escaping backslash with an invisible separator' do
      expect(polyfill('\\1. not a list')).to eq('&#8291;1. not a list')
    end

    it 'prevents kramdown from rendering an ordered list' do
      expect(markdown_to_html(polyfill('\\1. not a list'))).not_to include('<ol>')
    end

    it 'keeps the leading indentation' do
      expect(polyfill('  \\2. indented')).to eq('  &#8291;2. indented')
    end

    it 'leaves real ordered lists alone' do
      expect(polyfill('1. a list')).to eq('1. a list')
    end

    it 'leaves double-escaped backslashes alone' do
      expect(polyfill('\\\\1. text')).to eq('\\\\1. text')
    end
  end

  describe 'handled flag' do
    it 'is set when an escaped list was found' do
      polyfill('\\1. x')
      expect(processor.handled).to be true
    end

    it 'is not set otherwise' do
      polyfill('1. x')
      expect(processor.handled).to be_falsey
    end
  end

  it 'runs before other processors' do
    expect(processor.priority).to eq(30)
  end

  describe 'skip check' do
    it 'needs an escaped list number in markdown' do
      expect(['\\1. x', 'plain'].map { |m| processor.markdown_may_apply?(m) }).to eq([true, false])
    end

    it 'skips markdown with other backslashes' do
      expect(['a \\* b', '\\\\1. x', '\\1 x'].map { |m| processor.markdown_may_apply?(m) })
        .to eq([false, false, false])
    end
  end
end
