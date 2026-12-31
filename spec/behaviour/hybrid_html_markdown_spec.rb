# frozen_string_literal: true

# README "6. Hybrid HTML with Markdown".
RSpec.describe 'Hybrid HTML with Markdown (README)' do
  let(:doc) do
    render_page(<<~MD, layout: :default)
      <script type="text/markdown">
      # Hybrid HTML with Markdown is a not bad choice ^\\_^

      ## Table Usage

      | :        Fruits \\|\\| Food       : |||
      | :--------- | :-------- | :--------  |
      | Apple      | : Apple : | Apple      \\
      | Banana     |   Banana  | Banana     \\
      | Orange     |   Orange  | Orange     |
      | :   Rowspan is 4    : || How's it?  |
      |^^    A. Peach         ||   1. Fine :|
      |^^    B. Orange        ||^^ 2. Bad   |
      |^^    C. Banana        ||  It's OK!  |

      ## PlantUML Usage

      @startuml
      Bob -> Alice : hello
      @enduml

      ## Video Usage

      ![](https://www.youtube.com/watch?v=Ptk_1Dc2iPY)
      </script>
    MD
  end

  it 'replaces the markdown script block with rendered html' do
    expect(doc.at('script[type="text/markdown"]')).to be_nil
  end

  it 'renders markdown headings' do
    expect(doc.css('h1, h2').map { |h| squish(h) }).to eq([
      'Hybrid HTML with Markdown is a not bad choice ^_^',
      'Table Usage', 'PlantUML Usage', 'Video Usage'
    ])
  end

  it 'applies the table extensions' do
    big = doc.css('table td').find { |c| c['rowspan'] == '4' }
    expect([big['colspan'], squish(doc.at('thead th'))]).to eq(['2', 'Fruits || Food'])
  end

  it 'renders PlantUML diagrams' do
    expect(doc.at('img.plantuml')).not_to be_nil
  end

  it 'embeds media' do
    expect(doc.at('iframe')['src']).to eq('https://www.youtube-nocookie.com/embed/Ptk_1Dc2iPY')
  end

  it 'leaves other scripts alone' do
    doc = render_page(%(<script>var a = "**not markdown**";</script>\n), layout: :default)
    expect(doc.at('script').text).to eq('var a = "**not markdown**";')
  end
end
