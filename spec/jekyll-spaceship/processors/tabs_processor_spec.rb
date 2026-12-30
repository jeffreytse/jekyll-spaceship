# frozen_string_literal: true

RSpec.describe Jekyll::Spaceship::TabsProcessor do
  subject(:processor) { build_processor(described_class) }

  # markdown stage, kramdown, html stage
  def render(markdown, using: processor)
    render_markdown(using, markdown)
  end

  def sets(markdown, using: processor)
    render(markdown, using: using).css('div.tabbed')
  end

  def labels(set)
    set.css('> .tabbed-labels > label').map(&:text)
  end

  def blocks(set)
    set.css('> .tabbed-content > .tabbed-block')
  end

  TWO_TABS = <<~MD
    === "macOS"

        brew install foo

    === "Linux"

        apt install foo
  MD

  describe 'a tab group' do
    it 'renders consecutive tab blocks as one group' do
      set = sets(TWO_TABS).first
      expect(sets(TWO_TABS).size).to eq(1)
      expect(labels(set)).to eq(%w[macOS Linux])
      expect(blocks(set).map { |b| b.text.strip }).to eq(['brew install foo', 'apt install foo'])
      expect(set['data-tabs']).to eq('2')
    end

    it 'renders the content as paragraphs, de-indented' do
      expect(blocks(sets(TWO_TABS).first).first.at('> p').text).to eq('brew install foo')
    end

    it 'links each label to a radio input, the first checked' do
      set = sets(TWO_TABS).first
      inputs = set.css('> input[type=radio]')
      expect(inputs.size).to eq(2)
      expect(inputs.map { |i| i['name'] }.uniq.size).to eq(1)
      expect(set.css('> .tabbed-labels > label').map { |l| l['for'] }).to eq(inputs.map { |i| i['id'] })
      expect(inputs.map { |i| i.key?('checked') }).to eq([true, false])
    end

    it 'checks the tab marked with ===+' do
      inputs = sets(%(=== "A"\n\n    a\n\n===+ "B"\n\n    b\n)).first.css('> input')
      expect(inputs.map { |i| i.key?('checked') }).to eq([false, true])
    end

    it 'allows content directly under the label line' do
      set = sets(%(=== "A"\n    a\n=== "B"\n    b\n)).first
      expect(blocks(set).map { |b| b.text.strip }).to eq(%w[a b])
    end

    it 'leaves the text around the group alone' do
      doc = render("Before **text**.\n\n#{TWO_TABS}\nAfter text.\n")
      expect(doc.css('body > p').map(&:text)).to eq(['Before text.', 'After text.'])
      expect(doc.at('body > div.tabbed')).not_to be_nil
    end

    it 'ends the tab at the first line that is not indented' do
      doc = render(%(=== "A"\n\n    in tab\n\nnot in tab\n))
      expect(blocks(doc.at('div.tabbed')).first.text.strip).to eq('in tab')
      expect(doc.css('body > p').map(&:text)).to eq(['not in tab'])
    end
  end

  describe 'several groups' do
    let(:two_groups) { "#{TWO_TABS}\nBetween.\n\n#{TWO_TABS}" }

    it 'starts a new group after other text' do
      expect(sets(two_groups).size).to eq(2)
    end

    it 'starts a new group with ===!' do
      list = sets(%(=== "A"\n\n    a\n\n===! "B"\n\n    b\n\n=== "C"\n\n    c\n))
      expect(list.map { |set| labels(set) }).to eq([%w[A], %w[B C]])
    end

    it 'gives every input a unique id and every group its own name' do
      doc = render(two_groups)
      ids = doc.css('input').map { |i| i['id'] }
      expect(ids.size).to eq(4)
      expect(ids.uniq.size).to eq(4)
      expect(doc.css('input').map { |i| i['name'] }.uniq.size).to eq(2)
      expect(doc.css('label').map { |l| l['for'] }).to eq(ids)
    end
  end

  describe 'content' do
    it 'keeps code blocks and their indentation' do
      md = <<~MD
        === "Ruby"

            ```ruby
            def hi
              puts "hi"
            end
            ```

        === "Indented"

                indented code
                  more
      MD
      set = sets(md).first
      codes = blocks(set).map { |b| b.at('pre code').text }
      expect(codes).to eq(["def hi\n  puts \"hi\"\nend\n", "indented code\n  more\n"])
    end

    it 'keeps blank lines and lists in a tab' do
      md = %(=== "A"\n\n    First.\n\n    - one\n    - two\n\n    Last.\n)
      block = blocks(sets(md).first).first
      expect(block.css('li').map(&:text)).to eq(%w[one two])
      expect(block.css('> p').map(&:text)).to eq(%w[First. Last.])
    end

    it 'renders nested tabs' do
      md = %(=== "Outer"\n\n    === "In 1"\n\n        one\n\n    === "In 2"\n\n        two\n\n=== "Other"\n\n    other\n)
      outer = sets(md).first
      expect(labels(outer)).to eq(%w[Outer Other])
      inner = blocks(outer).first.at('div.tabbed')
      expect(labels(inner)).to eq(['In 1', 'In 2'])
      ids = render(md).css('input').map { |i| i['id'] }
      expect(ids.uniq.size).to eq(4)
    end

    it 'renders tabs inside a list item' do
      md = %(1. Install:\n\n    === "A"\n\n        a\n\n    === "B"\n\n        b\n\n2. Done\n)
      doc = render(md)
      set = doc.at('ol > li div.tabbed')
      expect(labels(set)).to eq(%w[A B])
      expect(doc.css('ol > li').size).to eq(2)
    end

    it 'escapes labels and keeps them as plain text' do
      set = sets(%(=== "<b>a</b> & *b* \"q\""\n\n    x\n)).first
      label = set.at('.tabbed-labels label')
      expect(label.text).to eq('<b>a</b> & *b* "q"')
      expect(label.at('b')).to be_nil
    end

    it 'leaves other processors working in a tab' do
      table = Jekyll::Spaceship::TableProcessor
      md = process_markdown(processor, %(=== "Table"\n\n    | a | b |\n    |---|---|\n    | 1 ||\n))
      site = Struct.new(:converters).new([Jekyll::Converters::Markdown.new(Jekyll.configuration('quiet' => true))])
      using = build_processor(table).tap { |p| p.instance_variable_set(:@page, Struct.new(:site).new(site)) }
      doc = render_markdown(using, md)
      expect(doc.at('div.tabbed td[colspan="2"]').text).to eq('1')
    end
  end

  describe 'text that is not a tab group' do
    it 'leaves === lines inside fenced code alone' do
      md = %(```markdown\n=== "A"\n\n    a\n```\n\n~~~\n=== "B"\n    b\n~~~\n)
      expect(process_markdown(processor, md)).to eq(md)
    end

    it 'leaves === lines inside a Liquid highlight or raw block alone' do
      md = %({% highlight md %}\n=== "A"\n    a\n{% endhighlight %}\n{% raw %}\n=== "B"\n    b\n{% endraw %}\n)
      expect(process_markdown(processor, md)).to eq(md)
    end

    it 'leaves an indented code block alone' do
      md = %(Text.\n\n    === "A"\n\n        a\n)
      expect(process_markdown(processor, md)).to eq(md)
    end

    it 'leaves lines that only look like tabs alone' do
      md = %(=== A\n\n    a\n\n=== "A" trailing\n\n    b\n\n===\n\ntext === "x"\n)
      expect(process_markdown(processor, md)).to eq(md)
    end

    it 'leaves text without tabs unchanged' do
      md = "# Title\n\nSome `code` and $x$ and {{ page.title }}.\n\n    indented\n"
      expect(process_markdown(processor, md)).to eq(md)
    end
  end

  describe 'may apply checks' do
    it 'only parses markdown holding a tab line' do
      expect(processor.markdown_may_apply?("a\n=== \"x\"\n")).to be(true)
      expect(processor.markdown_may_apply?("a\n  ===+ \"x\"\n")).to be(true)
      expect(processor.markdown_may_apply?("a === b\n")).to be(false)
    end

    it 'only parses html holding a tab group' do
      expect(processor.html_may_apply?('<p>a</p>')).to be(false)
      expect(processor.html_may_apply?('<div class="tabbed" data-tabs="2">')).to be(true)
    end
  end

  describe 'styles' do
    def page(markdown, using: processor)
      body = markdown_to_html(process_markdown(using, markdown))
      process_html(using, body, head: '<link rel="stylesheet" href="/site.css"><style>p{}</style>')
    end

    it 'adds the stylesheet once, before the site stylesheets' do
      doc = page("#{TWO_TABS}\nx\n\n#{TWO_TABS}")
      styles = doc.css("style[data-spaceship='tabs']")
      expect(styles.size).to eq(1)
      expect(doc.at('head').element_children.map(&:name)).to eq(%w[title style link style])
      expect(styles.first.text).to include('.tabbed>input:nth-child(2):checked~.tabbed-content>.tabbed-block:nth-child(2)')
      expect(styles.first.text).to include('prefers-color-scheme:dark')
    end

    it 'covers the largest group on the page' do
      md = (1..5).map { |i| %(=== "T#{i}"\n\n    #{i}\n) }.join("\n")
      css = page(md).at("style[data-spaceship='tabs']").text
      expect(css).to include('nth-child(5)')
      expect(css).not_to include('nth-child(6)')
    end

    it 'does not add the stylesheet with css: false' do
      using = build_processor(described_class, 'css' => false)
      expect(page(TWO_TABS, using: using).at("style[data-spaceship='tabs']")).to be_nil
    end

    it 'does not add the stylesheet to pages without tabs' do
      expect(page("plain\n").at("style[data-spaceship='tabs']")).to be_nil
    end

    it 'uses the configured class' do
      using = build_processor(described_class, 'class' => 'tabs')
      doc = page(TWO_TABS, using: using)
      expect(doc.at('div.tabs > .tabs-labels > label').text).to eq('macOS')
      expect(doc.at("style[data-spaceship='tabs']").text).to include('.tabs>input')
    end
  end
end
