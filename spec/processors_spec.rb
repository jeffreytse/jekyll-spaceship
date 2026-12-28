# frozen_string_literal: true

require 'jekyll'
require 'jekyll-spaceship'

processors = File.expand_path('../lib/jekyll-spaceship/processors', __dir__)
%w(emoji media mathjax mermaid plantuml table).each do |name|
  require File.join(processors, "#{name}-processor")
end

def html_page(body)
  "<!DOCTYPE html><html><head><title>t</title></head><body>#{body}</body></html>"
end

RSpec.describe Jekyll::Spaceship::EmojiProcessor do
  subject(:processor) { described_class.new }

  def render(body)
    Nokogiri::HTML(processor.on_handle_html(html_page(body))).at('body')
  end

  it 'replaces emoji markup in text nodes' do
    body = render('<p>hi :smile:</p>')
    img = body.at('p img.emoji')
    expect(img).not_to be_nil
    expect(img['alt']).to eq(':smile:')
  end

  it 'does not touch attribute values' do
    body = render('<p title="see :smile: here">attr</p>')
    p = body.at('p')
    expect(p['title']).to eq('see :smile: here')
    expect(p.text).to eq('attr')
    expect(p.at('img')).to be_nil
  end

  it 'skips excluded nodes and scripts' do
    body = render('<code>:smile:</code><script>var a=":smile:"</script>')
    expect(body.at('code').text).to eq(':smile:')
    expect(body.at('script').text).to include(':smile:')
    expect(body.css('img')).to be_empty
  end

  it 'escapes surrounding text and ignores unknown aliases' do
    body = render('<p>&lt;b&gt; :nope:smile: :tada:</p>')
    p = body.at('p')
    expect(p.at('b')).to be_nil
    expect(p.text).to include('<b> :nope')
    expect(p.css('img').map { |i| i['alt'] }).to eq([':smile:', ':tada:'])
  end

  it 'returns content unchanged when there is no emoji' do
    html = html_page('<p>plain: text</p>')
    expect(processor.on_handle_html(html)).to eq(html)
  end
end

RSpec.describe Jekyll::Spaceship::MediaProcessor do
  subject(:processor) { described_class.new }

  it 'escapes the title of embedded iframes' do
    src = 'https://www.youtube.com/watch?v=XA2WjJbmmoM'
    title = '"><script>alert(1)</script>'
    img = "<img src=\"#{src}\" title=\"#{CGI.escapeHTML(title)}\">"
    body = Nokogiri::HTML(processor.on_handle_html(html_page(img))).at('body')
    iframe = body.at('iframe')
    expect(iframe).not_to be_nil
    expect(iframe['title']).to eq(title)
    expect(body.at('script')).to be_nil
  end
end

RSpec.describe 'default config' do
  it 'does not load scripts from polyfill.io' do
    srcs = Jekyll::Spaceship::MathjaxProcessor.config['src']
    expect(srcs.grep(/polyfill\.io/)).to be_empty
  end

  it 'uses string keys for mermaid config' do
    expect(Jekyll::Spaceship::MermaidProcessor.config['config'])
      .to eq('theme' => 'default')
  end

  it 'passes mermaid config to the render url' do
    url = Jekyll::Spaceship::MermaidProcessor.new.get_url('graph TD; A-->B')
    encoded = url.sub('https://mermaid.ink/svg/', '')
    json = JSON.parse(Base64.urlsafe_decode64(encoded))
    expect(json['mermaid']).to eq('theme' => 'default')
  end

  it 'uses https for plantuml' do
    expect(Jekyll::Spaceship::PlantumlProcessor.config['src'])
      .to start_with('https://')
  end
end
