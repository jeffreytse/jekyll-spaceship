# frozen_string_literal: true

module Jekyll::Spaceship
  class PolyfillProcessor < Processor
    priority :high

    # a backslash before an ordered list number, e.g. "\\1. "
    ORDERED_LIST_ESCAPE = /(?<!\\)\\(?=\d+\.)/

    # Hiding code, math and liquid can't create a match (a hidden span
    # ends with its closing delimiter), so a match must exist up front
    def markdown_may_apply?(content)
      content.match?(ORDERED_LIST_ESCAPE)
    end

    def on_handle_markdown(content)
      # escape ordered list.
      return content unless content.include?('\\')
      # the backslash before an ordered list number becomes an invisible
      # separator, so the number isn't taken as a list marker
      content.gsub(ORDERED_LIST_ESCAPE) do
        self.handled = true
        '&#8291;'
      end
    end
  end
end
