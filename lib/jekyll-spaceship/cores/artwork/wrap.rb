# frozen_string_literal: true

module Jekyll::Spaceship
  module Artwork
    # Breaks a title into lines that fit a template, without measuring
    # fonts: a line holds `units`, a Latin character is one, a CJK
    # character or an emoji, about twice as wide, two.
    module Wrap
      WIDE = /[\p{Han}\p{Hiragana}\p{Katakana}\p{Hangul}\u3000-\u303f\uff00-\uff60\uffe0-\uffe6]|\p{Extended_Pictographic}/.freeze
      # CJK punctuation that can't start a line: it goes with the character before
      CLOSING = /\A[、。，．：；！？）」』】〉》〕）｝％・ー]\z/.freeze
      ELLIPSIS = '…'

      # The lines of text, at most max_lines; the last one ends with an
      # ellipsis when the text is longer
      def self.lines(text, units:, max_lines:)
        lines = []
        line = []
        tokens(text).each do |token|
          if token == ' '
            line << token unless line.empty?
            next
          end
          pieces(token, units).each do |piece|
            if !line.empty? && width(line.join + piece) > units
              lines << line.join.rstrip
              line = []
            end
            line << piece
          end
        end
        lines << line.join.rstrip unless line.empty?
        return lines if lines.size <= max_lines

        lines.first(max_lines - 1) << ellipsis(lines[max_lines - 1], units)
      end

      # Up to two initials: the first letter of the first two words, or a
      # single CJK character
      def self.initials(text)
        words = text.to_s.scan(/[[:alnum:]]+/)
        return '' if words.empty?
        return words.first[0] if words.first[0].match?(WIDE)

        words.first(2).map { |word| word[0].upcase }.join
      end

      # Words, single wide characters (with the punctuation closing them)
      # and spaces
      def self.tokens(text)
        tokens = []
        text.to_s.strip.each_grapheme_cluster do |char|
          if char.match?(/\A\s+\z/)
            tokens << ' ' unless tokens.last == ' '
          elsif char.match?(CLOSING) && !tokens.empty? && tokens.last != ' '
            tokens[-1] += char
          elsif char.match?(WIDE) || tokens.empty? || tokens.last == ' ' || tokens.last.match?(WIDE)
            tokens << char
          else
            tokens[-1] += char
          end
        end
        tokens
      end

      # A word longer than a line, broken into lines
      def self.pieces(token, units)
        return [token] if width(token) <= units

        token.each_grapheme_cluster.each_with_object(['']) do |char, pieces|
          pieces << '' if width(pieces.last + char) > units
          pieces[-1] += char
        end
      end

      # The estimated width of a text in ems, in a bold sans-serif font:
      # narrow, upper case and wide characters told apart
      def self.ems(text)
        text.to_s.each_grapheme_cluster.sum do |char|
          case char
          when WIDE then 1.05
          when /[ilj.,:;'!|ftrI\s]/ then 0.32
          when /[MWmw@%]/ then 0.88
          when /[[:upper:]]/ then 0.7
          when /[[:digit:]]/ then 0.6
          else 0.56
          end
        end
      end

      def self.width(text)
        text.each_grapheme_cluster.sum { |char| char.match?(WIDE) ? 2 : 1 }
      end

      def self.ellipsis(line, units)
        chars = line.each_grapheme_cluster.to_a
        words = line.include?(' ') && !line.match?(WIDE)
        chars.pop while !chars.empty? && width(chars.join) + 1 > units
        # cut Latin text at a word, not inside one
        if words
          cut = chars.join
          cut = cut[0, cut.rindex(' ')] if cut.length < line.length && line[cut.length] != ' ' && cut.include?(' ')
          chars = cut.each_grapheme_cluster.to_a
        end
        "#{chars.join.sub(/[\s[:punct:]]+\z/, '')}#{ELLIPSIS}"
      end

      private_class_method :tokens, :pieces, :ellipsis
    end
  end
end
