# frozen_string_literal: true

module Jekyll::Spaceship
  class PolyfillProcessor < Processor
    priority :high

    def markdown_may_apply?(content)
      content.include?('\\')
    end

    def on_handle_markdown(content)
      # escape ordered list.
      return content unless content.include?('\\')
      # the backslash before an ordered list number becomes an invisible
      # separator, so the number isn't taken as a list marker
      content.gsub(/(?<!\\)\\(?=\d+\.)/) do
        self.handled = true
        '&#8291;'
      end
    end
  end
end
