# frozen_string_literal: true

RSpec.describe 'building a site with alerts and callouts' do
  include SiteHelpers

  before(:all) do
    @built = build_site(
      {
        'index.md' => <<~MD,
          ---
          layout: default
          title: Alerts
          ---
          > [!NOTE]
          > Useful information.

          > [!TIP] Use the *cache*
          > Builds are faster.

          > [!FAQ]- Why is it folded?
          > Because of the `-`.

          > [!bug]+
          > Open by default.

          > [!UNKNOWN]
          > Stays a quote.
        MD
        'plain.md' => "---\nlayout: default\n---\n> Just a quote.\n"
      },
      config: { 'jekyll-spaceship' => { 'alert-processor' => { 'titles' => { 'bug' => 'Known bug' } } } }
    )
  end

  after(:all) { @built.cleanup }

  let(:doc) { @built.html('index.html') }

  it 'renders every alert with its canonical type' do
    classes = doc.css('.markdown-alert').map { |node| [node.name, node['class'].split.last] }
    expect(classes).to eq([%w[div markdown-alert-note], %w[div markdown-alert-tip],
                           %w[details markdown-alert-question], %w[details markdown-alert-bug]])
  end

  it 'renders custom titles with inline Markdown' do
    title = doc.at('.markdown-alert-tip .markdown-alert-title')
    expect([title.text, title.at('em').text]).to eq(['Use the cache', 'cache'])
  end

  it 'folds with - and opens with +' do
    folded, open = doc.css('details.markdown-alert').to_a
    expect([folded['open'], folded.at('summary').text, folded.at('code').text]).to eq([nil, 'Why is it folded?', '-'])
    expect([open['open'], open.at('summary').text]).to eq(['', 'Known bug'])
  end

  it 'leaves unknown types as blockquotes' do
    expect(doc.at('blockquote p').text).to eq("[!UNKNOWN]\nStays a quote.")
  end

  it 'adds the stylesheet once, only to pages with alerts' do
    expect(doc.css("style[data-spaceship='alert']").size).to eq(1)
    expect(@built.html('plain.html').at("style[data-spaceship='alert']")).to be_nil
  end
end
