# frozen_string_literal: true

RSpec.describe 'media in a site' do
  include SiteHelpers

  context 'with the default processors' do
    before(:all) do
      @built = build_site({ 'index.md' => <<~MARKDOWN })
        ---
        layout: default
        ---
        | a | b |
        |---|---|
        | ![td](https://www.youtube.com/watch?v=dQw4w9WgXcQ) | x |
      MARKDOWN
    end

    after(:all) { @built.cleanup }

    it 'embeds media in a table cell' do
      cell = @built.html('index.html').at('td')
      expect([cell.at('img'), cell.at('iframe')&.[]('src')])
        .to eq([nil, 'https://www.youtube-nocookie.com/embed/dQw4w9WgXcQ'])
    end
  end

  it 'runs after the table processor' do
    expect(Jekyll::Spaceship::MediaProcessor.new.priority).to be < Jekyll::Spaceship::TableProcessor.new.priority
  end
end
