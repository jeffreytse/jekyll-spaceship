# frozen_string_literal: true

module Jekyll::Spaceship
  class PolyfillProcessor < Processor
    priority :high

    def on_handle_markdown(content)
      # escape ordered list.
      return content unless content.include?('\\')
      rexp = /(\s*)(?<!\\)\\(?=\d+\.)/
      content.gsub(rexp) do
        self.handled = true
        "#{$1}&#8291;"
      end
    end
  end
end
