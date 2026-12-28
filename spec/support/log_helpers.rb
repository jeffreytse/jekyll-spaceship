# frozen_string_literal: true

# The plugin logs through Jekyll.logger, which writes to the stdout it was
# created with, so RSpec's output matchers can't see it. Collect messages
# at a level instead.
module LogHelpers
  def logged(level = :warn)
    messages = []
    allow(Jekyll.logger).to receive(level).and_wrap_original do |original, topic, message = nil, &block|
      messages << "#{topic} #{message}"
      original.call(topic, message, &block)
    end
    yield
    messages.join("\n")
  end
end

RSpec.configure { |config| config.include LogHelpers }
