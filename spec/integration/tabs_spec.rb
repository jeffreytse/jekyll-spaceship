# frozen_string_literal: true

RSpec.describe 'building a site with content tabs' do
  include SiteHelpers

  TABS_SITE_LAYOUT = <<~HTML
    <!DOCTYPE html>
    <html><head><title>{{ page.title }}</title>
    <link rel="stylesheet" href="/site.css"></head>
    <body>{{ content }}</body></html>
  HTML

  before(:all) do
    @built = build_site(
      {
        '_layouts/default.html' => TABS_SITE_LAYOUT,
        'index.md' => <<~MD,
          ---
          layout: default
          title: Tabs
          ---
          Install it:

          === "macOS"

              ```sh
              brew install foo
              ```

          === "Table"

              | a | b |
              |---|---|
              | 1 ||

          ```markdown
          === "Not a tab"
              text
          ```
        MD
        'plain.md' => "---\nlayout: default\n---\nNo tabs === here.\n"
      }
    )
  end

  after(:all) { @built.cleanup }

  let(:doc) { @built.html('index.html') }

  it 'renders the tab group' do
    set = doc.at('div.tabbed')
    expect(set.css('.tabbed-labels label').map(&:text)).to eq(%w[macOS Table])
    expect(set.at('.tabbed-block pre code').text).to eq("brew install foo\n")
  end

  it 'lets the table processor work inside a tab' do
    expect(doc.at('div.tabbed td[colspan="2"]').text).to eq('1')
  end

  it 'leaves a tab line in fenced code as code' do
    expect(doc.css('div.tabbed').size).to eq(1)
    expect(doc.css('pre code').last.text).to include('=== "Not a tab"')
  end

  it 'adds the stylesheet once before the site stylesheet' do
    head = doc.at('head').element_children.map { |el| el['data-spaceship'] || el.name }
    expect(head).to eq(%w[title tabs link])
  end

  it 'leaves pages without tabs alone' do
    page = @built.html('plain.html')
    expect(page.at("style[data-spaceship='tabs']")).to be_nil
    expect(page.at('p').text).to eq('No tabs === here.')
  end
end
