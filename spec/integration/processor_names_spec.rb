# frozen_string_literal: true

RSpec.describe 'naming processors in _config.yml' do
  include SiteHelpers

  after { Jekyll::Spaceship::Manager.class_variable_set(:@@_processors, []) }

  it 'adds a processor to the defaults by its short name, with settings under it' do
    built = build_site(
      { 'index.md' => "---\n---\n:smile:\n\n| a |\n|---|\n| 1 |\n" },
      config: { 'jekyll-spaceship' => {
        'processors' => %w[defaults search],
        'emoji' => { 'css' => { 'class' => 'icon' } },
        'search' => { 'filename' => 'index.json' }
      } }
    )
    doc = built.html('index.html')
    expect(doc.at('span.icon')).not_to be_nil
    expect(doc.at('table')).not_to be_nil
    expect(JSON.parse(built.output('index.json'))).to be_a(Array)
  ensure
    built&.cleanup
  end

  it 'names a processor that does not exist in a warning' do
    warnings = []
    allow(Jekyll.logger).to receive(:warn).and_wrap_original do |original, topic, message = nil|
      warnings << message.to_s
      original.call(topic, message)
    end
    built = build_site({ 'index.md' => "---\n---\nhi\n" },
                       config: { 'jekyll-spaceship' => { 'processors' => %w[defaults sitemapp] } })
    expect(warnings.grep(/unknown processor `sitemapp`/).size).to eq(1)
  ensure
    built&.cleanup
  end
end
