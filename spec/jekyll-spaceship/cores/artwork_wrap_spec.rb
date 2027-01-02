# frozen_string_literal: true

RSpec.describe Jekyll::Spaceship::Artwork::Wrap do
  def lines(text, units: 20, max_lines: 3)
    described_class.lines(text, units: units, max_lines: max_lines)
  end

  it 'breaks Latin titles between words' do
    expect(lines('The quick brown fox jumps over the lazy dog')).to eq(['The quick brown fox', 'jumps over the lazy', 'dog'])
  end

  it 'keeps a short title on one line, with its spaces collapsed' do
    expect(lines("  Hello \n  world  ")).to eq(['Hello world'])
  end

  it 'breaks a word longer than a line' do
    expect(lines('a' * 25, units: 10)).to eq(['a' * 10, 'a' * 10, 'a' * 5])
  end

  it 'counts CJK characters double and breaks between them' do
    expect(lines('使用Jekyll构建个人博客的完整指南', units: 12))
      .to eq(['使用Jekyll构', '建个人博客的', '完整指南'])
  end

  it 'keeps closing punctuation off the start of a line' do
    expect(lines('一二三四五，六七', units: 10)).to eq(['一二三四', '五，六七'])
  end

  it 'counts emoji double and keeps their sequences whole' do
    family = "\u{1F468}\u200D\u{1F469}\u200D\u{1F467}"
    expect(lines("#{family}#{family}#{family}", units: 4)).to eq([family * 2, family])
  end

  it 'stops at the line limit with an ellipsis' do
    result = lines('one two three four five six seven eight nine ten', units: 10, max_lines: 2)
    expect(result).to eq(['one two', 'three…'])
    expect(result.last.length).to be <= 10
  end

  it 'leaves text alone: escaping is the template\'s' do
    expect(lines('<a & "b">')).to eq(['<a & "b">'])
  end

  it 'gives nothing for a blank title' do
    expect(lines(' ')).to eq([])
  end

  describe '.initials' do
    it 'takes the first letters of the first two words, upper case' do
      expect(described_class.initials('hello big world')).to eq('HB')
      expect(described_class.initials('Jekyll')).to eq('J')
    end

    it 'takes one CJK character' do
      expect(described_class.initials('使用 Jekyll')).to eq('使')
    end

    it 'skips punctuation' do
      expect(described_class.initials('"Quoted" (title)')).to eq('QT')
    end

    it 'is empty for a blank title' do
      expect(described_class.initials('')).to eq('')
    end
  end
end
