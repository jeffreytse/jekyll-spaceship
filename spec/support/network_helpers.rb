# frozen_string_literal: true

require 'net/http'

# Specs must never hit the network. Real requests raise; stub the
# responses you need with `stub_http`.
module NetworkHelpers
  # Not a StandardError: processors rescue those around HTTP calls, which
  # would hide an accidental request.
  class NetworkDisabledError < Exception; end # rubocop:disable Lint/InheritException

  def stub_http(url, body:, content_type: 'text/html', status: 200)
    klass = Net::HTTPResponse::CODE_TO_OBJ[status.to_s]
    response = klass.new('1.1', status.to_s, 'stubbed')
    response['Content-Type'] = content_type
    response.instance_variable_set(:@body, body.dup)
    response.instance_variable_set(:@read, true)
    allow(Net::HTTP).to receive(:get_response).with(URI(url)).and_return(response)
    response
  end
end

RSpec.configure do |config|
  config.before do
    allow(Net::HTTP).to receive(:get_response) do |uri|
      raise NetworkHelpers::NetworkDisabledError,
            "Unexpected HTTP request to #{uri}; stub it with stub_http"
    end
  end
end
