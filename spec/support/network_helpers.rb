# frozen_string_literal: true

require 'net/http'

# Specs must never hit the network. Real requests raise; stub the
# responses you need with `stub_http`.
module NetworkHelpers
  # Not a StandardError: processors rescue those around HTTP calls, which
  # would hide an accidental request.
  class NetworkDisabledError < Exception; end # rubocop:disable Lint/InheritException

  # A connection made by a stubbed Net::HTTP.start: answers requests
  # with the responses stubbed for its host and port
  class FakeConnection
    def initialize(host, port, stubs)
      @host = host
      @port = port
      @stubs = stubs
    end

    def request(req)
      @stubs.fetch([@host, @port, req.path]) do
        raise NetworkDisabledError,
              "Unexpected HTTP request to #{@host}:#{@port}#{req.path}; stub it with stub_http"
      end
    end
  end

  def stub_http(url, body:, content_type: 'text/html', status: 200)
    klass = Net::HTTPResponse::CODE_TO_OBJ[status.to_s]
    response = klass.new('1.1', status.to_s, 'stubbed')
    response['Content-Type'] = content_type
    response.instance_variable_set(:@body, body.dup)
    response.instance_variable_set(:@read, true)
    allow(Net::HTTP).to receive(:get_response).with(URI(url)).and_return(response)
    uri = URI(url)
    http_stubs[[uri.host, uri.port, uri.request_uri]] = response
    response
  end

  def http_stubs
    @http_stubs ||= {}
  end
end

RSpec.configure do |config|
  config.before do
    allow(Net::HTTP).to receive(:get_response) do |uri|
      raise NetworkHelpers::NetworkDisabledError,
            "Unexpected HTTP request to #{uri}; stub it with stub_http"
    end
    allow(Net::HTTP).to receive(:start) do |host, port, *_args, &block|
      block.call(NetworkHelpers::FakeConnection.new(host, port, http_stubs))
    end
    # hosts found unreachable are skipped for the rest of a build
    Jekyll::Spaceship::Processor.reset_unreachable_hosts
  end
end
