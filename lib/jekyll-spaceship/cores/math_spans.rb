# frozen_string_literal: true

module Jekyll::Spaceship
  # What counts as math in text, from mathjax-processor's settings: its
  # MathJax delimiters (config.tex.inlineMath and displayMath) and the
  # `dollars` rule for a single $. Processors that leave math alone
  # (mathjax, emoji, polyfill) share it, so they agree on what math is.
  #
  # A single $ follows the Pandoc rule by default: it opens math before a
  # non-space and closes it after one, not before a digit, so "$5 and $10"
  # holds no math. dollars.allow_space: true lets whitespace sit just
  # inside, dollars.allow_digits: true lets a digit follow the closing $.
  class MathSpans
    SECTION = 'mathjax-processor'
    DEFAULTS = {
      'config' => {
        'tex' => {
          'inlineMath' => [['$', '$'], ['\\(', '\\)']],
          'displayMath' => [['$$', '$$'], ['\\[', '\\]']]
        }
      },
      'dollars' => {
        'allow_space' => false,
        'allow_digits' => false
      }
    }.freeze

    # Any character
    ANY = '[\s\S]'
    # Any character, but no blank line
    IN_PARAGRAPH = '(?:(?!\n[ \t]*\n)[\s\S])'

    # The spans of the site's settings, as Config holds them
    def self.current
      section = Config.store(SECTION, nil)
      return @current if @current && @current_section.equal?(section)

      @current_section = section
      @current = new(section || {})
    end

    # settings: mathjax-processor's section, over DEFAULTS
    def initialize(settings)
      settings = Config.deep_merge(Marshal.load(Marshal.dump(DEFAULTS)), settings.to_h)
      @allow_space = settings.dig('dollars', 'allow_space') == true
      @allow_digits = settings.dig('dollars', 'allow_digits') == true
      @delimiters = %w(tex tex2jax).flat_map do |t|
        %w(inlineMath displayMath).flat_map { |m| Array(settings.dig('config', t, m)) }
      end
      # the longest opener first, so $$x$$ is display math, not two
      # empty $ expressions
      @delimiters = @delimiters.select { |d| d.is_a?(Array) && d.size == 2 }
                               .uniq.sort_by { |open, _| -open.to_s.size }
      @patterns = {}
    end

    attr_reader :delimiters

    # The opening delimiters
    def openers
      @delimiters.map(&:first)
    end

    # Whether $ is an inline delimiter
    def dollar?
      @delimiters.include?(['$', '$'])
    end

    # A pattern per delimiter pair, in order: group 1 is the expression,
    # group 2 its body. char: what the body is made of (ANY, IN_PARAGRAPH,
    # or e.g. a class leaving out a boundary character).
    def patterns(char = ANY)
      @patterns[char] ||= @delimiters.map { |open, close| pattern(open, close, char) }.freeze
    end

    # The ranges of the math in text, in order
    def ranges(text, char = ANY)
      return [] unless openers.any? { |opener| text.include?(opener) }

      union = (@unions ||= {})[char] ||= Regexp.union(patterns(char))
      text.to_enum(:scan, union).map { Regexp.last_match.begin(0)...Regexp.last_match.end(0) }
    end

    # The first $ ... $ in text that is math only with whitespace allowed
    # just inside, so a page written for the looser rule can be told
    # about it; nil when whitespace is allowed, $ is no delimiter, or it
    # looks like a price (a digit right after the opening $)
    def spaced(text, char = ANY)
      return nil if @allow_space || !dollar? || !text.include?('$')

      spaced = (@spaced ||= {})[char] ||= Regexp.union(
        *patterns(char).reject { |p| p.equal?(dollar_pattern(char)) },
        dollar_pattern(char, allow_space: true)
      )
      text.scan(spaced) do
        expr = Regexp.last_match(0)
        next unless expr.start_with?('$') && !expr.start_with?('$$')
        next if expr.match?(/\A\$\d/)
        return expr if expr.match?(/\A\$\s|\s\$\z/)
      end
      nil
    end

    private

    def pattern(open, close, char)
      return dollar_pattern(char) if open == '$' && close == '$'

      btag = Regexp.escape(open)
      etag = Regexp.escape(close)
      # a delimiter after a lone backslash is escaped
      /((?<!(?<!\\)\\)#{btag}(#{char}*?)(?<!(?<!\\)\\)#{etag})/
    end

    # A single $: not touching another $, so it is no half of $$
    def dollar_pattern(char, allow_space: @allow_space)
      (@dollar ||= {})[[char, allow_space]] ||= begin
        open = allow_space ? '(?=\s*[^\s$])' : '(?=[^\s$])'
        close = allow_space ? '' : '(?<=\S)'
        digit = @allow_digits ? '' : '(?!\d)'
        /((?<!\$)(?<!(?<!\\)\\)\$#{open}(#{char}*?)#{close}(?<!(?<!\\)\\)\$(?!\$)#{digit})/
      end
    end
  end
end
