# frozen_string_literal: true

# #74, #62: Markdown that Liquid adds to a page, from an include or a
# variable, used to reach Kramdown without the markdown stage
RSpec.describe 'markdown added by Liquid' do
  include SiteHelpers

  TABLE = "| a | b |\n|---|---|\n| :  merged  : ||\n"

  after { @built&.cleanup }

  def build(files)
    @built = build_site(files)
  end

  it 'handles tables from an include' do
    build(
      '_includes/table.md' => TABLE,
      'page.md' => "---\nlayout: default\n---\n{% include table.md %}\n"
    )
    cell = @built.html('page.html').at('td')
    expect([cell['colspan'], cell.text.strip]).to eq(['2', 'merged'])
  end

  it 'handles math from a Liquid variable' do
    build('page.md' => "---\nlayout: default\nformula: 'c +_{E} d +_{E} e'\n---\nSee ${{ page.formula }}$ here.\n")
    html = @built.output('page.html')
    expect(html).to include('$c +_{E} d +_{E} e$')
    expect(html).not_to include('<em>')
    expect(html).to include('MathJax')
  end

  it 'handles includes in posts and collection documents' do
    @built = build_site(
      {
        '_includes/table.md' => TABLE,
        '_posts/2024-01-01-post.md' => "---\nlayout: default\n---\n{% include table.md %}\n",
        '_notes/note.md' => "---\nlayout: default\n---\n{% include table.md %}\n"
      },
      config: { 'collections' => { 'notes' => { 'output' => true } } }
    )
    expect(@built.html('2024/01/01/post.html').at('td')['colspan']).to eq('2')
    expect(@built.html('notes/note.html').at('td')['colspan']).to eq('2')
  end

  it 'keeps Liquid written inside raw tags as text' do
    build('page.md' => "---\nlayout: default\n---\n{% raw %}`{{ page.title }}` and {{ x }}{% endraw %}\n")
    text = @built.html('page.html').at('p').text
    expect(text).to eq('{{ page.title }} and {{ x }}')
  end

  it 'still renders pages without Liquid' do
    build('page.md' => "---\nlayout: default\nrender_with_liquid: false\n---\n#{TABLE}")
    expect(@built.html('page.html').at('td')['colspan']).to eq('2')
  end
end
