# frozen_string_literal: true

RSpec.describe 'code block titles in a site' do
  include SiteHelpers

  after(:all) { Jekyll::Spaceship::Manager.class_variable_set(:@@_processors, []) }

  CODE_TITLE_PAGE = <<~MD
    ---
    layout: default
    ---
    | a | b |
    |---|---|
    | 1 | $x^2$ |

    ```yaml title="_config.yml"
    plugins: [jekyll-spaceship]
    ```

    ```ruby
    puts 1
    ```
  MD

  it 'adds the title bar with the default processors' do
    built = build_site({ 'index.md' => CODE_TITLE_PAGE, 'plain.md' => "---\nlayout: default\n---\n```ruby\nputs 1\n```\n" })
    doc = built.html('index.html')
    expect(doc.at('.code-block > .code-title').text).to eq('_config.yml')
    expect(doc.at('.code-block > .language-yaml').text).to eq("plugins: [jekyll-spaceship]\n")
    expect(doc.css('.code-block').size).to eq(1)
    expect(doc.css('head style[data-spaceship="code"]').size).to eq(1)
    expect(built.output('index.html')).not_to include('data-spaceship-code-title')
    # other processors still run on the page
    expect(doc.at('table td').text).to eq('1')
    expect(doc.at('script[src*="mathjax"]')).not_to be_nil

    plain = built.output('plain.html')
    expect(plain).to include('<div class="language-ruby highlighter-rouge"><div class="highlight">')
    expect(plain).not_to include('code-title')
  ensure
    built&.cleanup
  end

  it 'leaves pages without titles unparsed' do
    allow(Jekyll::Spaceship::Html).to receive(:parse).and_call_original
    built = build_site({ 'plain.md' => "---\nlayout: default\n---\n```ruby\nputs 1\n```\n" })
    expect(Jekyll::Spaceship::Html).not_to have_received(:parse)
  ensure
    built&.cleanup
  end

  it 'is turned off by leaving it out of the processors' do
    built = build_site(
      { 'index.md' => CODE_TITLE_PAGE },
      config: { 'jekyll-spaceship' => { 'processors' => ['table-processor'] } }
    )
    expect(built.html('index.html').at('.code-title')).to be_nil
  ensure
    built&.cleanup
  end
end
