# frozen_string_literal: true

# What counts as math in text, as mathjax-processor's settings say: shared
# by the processors that leave math alone.
RSpec.describe Jekyll::Spaceship::MathSpans do
  def spans(settings = {})
    described_class.new(settings)
  end

  def math(text, settings = {})
    spans(settings).ranges(text).map { |range| text[range] }
  end

  def store_mathjax(section)
    Jekyll::Spaceship::Config.class_variable_get(:@@store)['mathjax-processor'] = section
  end

  describe 'single $, by default (the Pandoc rule)' do
    it 'pairs $ that touch the math' do
      expect(math('a $x$ and $y_1 + z$ b')).to eq(['$x$', '$y_1 + z$'])
    end

    it 'does not pair $ with whitespace just inside' do
      expect(['a $ x $ b', 'a $x $ b', 'a $ x$ b'].map { |text| math(text) }).to all(be_empty)
    end

    it 'does not close math at a $ followed by a digit' do
      expect(math('$x$5')).to eq([])
      expect(math('Costs $5 for one and $10 for two.')).to eq([])
    end

    it 'does not take \$ for a delimiter' do
      expect(math('\$x$ and \$y\$')).to eq([])
    end
  end

  describe 'dollars settings' do
    it 'allow_space: pairs $ with whitespace just inside' do
      expect(math('a $ x $ b', 'dollars' => { 'allow_space' => true })).to eq(['$ x $'])
    end

    it 'allow_digits: closes math before a digit' do
      expect(math('$x$5', 'dollars' => { 'allow_digits' => true })).to eq(['$x$'])
    end
  end

  describe 'delimiters' do
    it 'takes $$, \( \) and \[ \] for math' do
      expect(math('$$ a $$ \(b\) \[c\]')).to eq(['$$ a $$', '\(b\)', '\[c\]'])
    end

    it 'takes no $ for math when inlineMath has no $ pair' do
      settings = { 'config' => { 'tex' => { 'inlineMath' => [['\\(', '\\)']] } } }
      expect(math('$x$ and \(y\) and $$z$$', settings)).to eq(['\(y\)', '$$z$$'])
    end

    it 'takes no $$ for math when displayMath has no $$ pair' do
      settings = { 'config' => { 'tex' => { 'displayMath' => [['\\[', '\\]']] } } }
      expect(math('$$z$$ and \[w\]', settings)).to eq(['\[w\]'])
    end
  end

  describe '.current' do
    it 'follows the mathjax settings of the site' do
      expect(described_class.current.ranges('a $ x $ b')).to eq([])
      store_mathjax('dollars' => { 'allow_space' => true })
      expect(described_class.current.ranges('a $ x $ b')).to eq([2...7])
    end
  end

  describe '#spaced' do
    it 'finds $ ... $ that only pairs with whitespace allowed, prices aside' do
      expect(spans.spaced('a $ x $ b')).to eq('$ x $')
      expect(spans.spaced('Costs $5 for one and $ 10.')).to be_nil
      expect(spans.spaced('a $x$ b')).to be_nil
    end

    it 'finds nothing when whitespace is allowed, or $ is no delimiter' do
      expect(spans('dollars' => { 'allow_space' => true }).spaced('a $ x $ b')).to be_nil
      expect(spans('config' => { 'tex' => { 'inlineMath' => [] } }).spaced('a $ x $ b')).to be_nil
    end
  end
end
