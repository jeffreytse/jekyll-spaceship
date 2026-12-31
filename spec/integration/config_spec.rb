# frozen_string_literal: true

RSpec.describe 'configuring the plugin in _config.yml' do
  include SiteHelpers

  page = <<~MD
    ---
    layout: default
    ---
    Hi :smile: and $x^2$ with [a link](https://example.com)

    | a | b |
    |---|---|
    | 1 ||
  MD

  context 'with processor options' do
    before(:all) do
      @built = build_site(
        {
          '_config.yml' => <<~YML,
            jekyll-spaceship:
              emoji-processor:
                css:
                  class: my-emoji
              element-processor:
                css:
                  - a:
                      props:
                        target: _blank
                        rel: noopener noreferrer
          YML
          'index.md' => page
        }
      )
    end

    after(:all) { @built.cleanup }

    let(:html) { @built.html('index.html') }

    it 'overrides processor defaults' do
      expect(html.at('span[role="img"]')['class']).to eq('my-emoji')
    end

    it 'applies element processor rules' do
      link = html.at('a[href="https://example.com"]')
      expect([link['target'], link['rel']]).to eq(['_blank', 'noopener noreferrer'])
    end

    it 'keeps the defaults of other processors' do
      expect(html.at('tbody td')['colspan']).to eq('2')
    end
  end

  context 'with a limited processors list' do
    before(:all) do
      @built = build_site(
        {
          '_config.yml' => "jekyll-spaceship:\n  processors:\n    - table-processor\n",
          'index.md' => page
        }
      )
    end

    after(:all) { @built.cleanup }

    let(:html) { @built.html('index.html') }

    it 'runs the listed processors' do
      expect(html.at('tbody td')['colspan']).to eq('2')
    end

    it 'does not run emoji processor' do
      expect(html.at('img')).to be_nil
      expect(html.at('body').text).to include(':smile:')
    end

    it 'does not run mathjax processor' do
      expect(html.at('head').inner_html).not_to include('MathJax')
    end
  end
end
