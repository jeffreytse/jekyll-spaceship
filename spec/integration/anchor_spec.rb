# frozen_string_literal: true

RSpec.describe 'heading anchors in a site' do
  include SiteHelpers

  page = <<~MD
    ---
    layout: default
    ---
    # Title

    ## Install :smile:

    ## Café 中文
  MD

  context 'with the anchor processor enabled' do
    before(:all) do
      @built = build_site(
        {
          '_config.yml' => <<~YML,
            jekyll-spaceship:
              processors:
                - emoji-processor
                - anchor-processor
              anchor-processor:
                symbol: '¶'
          YML
          'index.md' => page
        }
      )
    end

    after(:all) { @built.cleanup }

    let(:html) { @built.html('index.html') }

    it 'adds links to h2 headings with ids' do
      links = html.css('h2 a.anchor')
      expect(links.map { |a| a['href'] }).to eq(['#install-smile', '#caf%C3%A9-%E4%B8%AD%E6%96%87'])
      expect(links.map(&:text)).to eq(%w[¶ ¶])
      expect(html.at('h1 a')).to be_nil
    end

    it 'keeps the emoji and labels the link with the text' do
      heading = html.at('h2#install-smile')
      expect(heading.at('span.emoji').text).to eq('😄')
      expect(heading.at('a.anchor')['aria-label']).to eq('Link to Install 😄')
    end

    it 'adds the stylesheet once' do
      expect(html.css('head style[data-spaceship="anchor"]').size).to eq(1)
    end
  end

  context 'with the default processors' do
    before(:all) { @built = build_site({ 'index.md' => page }) }

    after(:all) { @built.cleanup }

    it 'adds no anchors' do
      html = @built.html('index.html')
      expect(html.at('a.anchor')).to be_nil
      expect(html.at('style[data-spaceship="anchor"]')).to be_nil
    end
  end
end
