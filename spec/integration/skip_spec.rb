# frozen_string_literal: true

RSpec.describe 'pages a processor has nothing to do with' do
  include SiteHelpers

  after(:all) { Jekyll::Spaceship::Manager.class_variable_set(:@@_processors, []) }

  it 'are never parsed when no processor applies' do
    # where each parse came from, for a readable failure
    callers = []
    allow(Jekyll::Spaceship::Html).to receive(:parse).and_wrap_original do |original, html|
      callers << caller.grep(%r{jekyll-spaceship/cores}).first
      original.call(html)
    end
    built = build_site(
      { 'quiet.md' => "---\nlayout: default\ntitle: Quiet\n---\nJust text & [a link](/x?a=1&b=2)\n" }
    )
    expect(callers).to eq([])
    expect(built.output('quiet.html')).to include('<p>Just text &amp; <a href="/x?a=1&amp;b=2">a link</a></p>')
  ensure
    built&.cleanup
  end

  it 'are parsed once a processor applies' do
    allow(Jekyll::Spaceship::Html).to receive(:parse).and_call_original
    built = build_site({ 'hi.md' => "---\nlayout: default\n---\nHi :smile:\n" })
    expect(Jekyll::Spaceship::Html).to have_received(:parse).once
    expect(built.html('hi.html').at('span.emoji')).not_to be_nil
  ensure
    built&.cleanup
  end
end
