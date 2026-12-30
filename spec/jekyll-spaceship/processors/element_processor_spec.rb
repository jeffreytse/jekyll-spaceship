# frozen_string_literal: true

RSpec.describe Jekyll::Spaceship::ElementProcessor do
  def sample_body
    '<a class="link" href="/x" title="t">A</a><p id="p"><i>1</i><i>2</i></p>'
  end

  # Build a processor with the given `css` rules, starting from the class
  # defaults: Processor#config is shared through the global Config store
  # and may hold another spec's site config.
  def processor_with(css)
    processor = described_class.new
    processor.instance_variable_set(:@config, described_class.config.merge('css' => css))
    processor
  end

  def render(css, body = sample_body)
    @processor = processor_with(css)
    process_html(@processor, body).at('body')
  end

  describe 'string rules' do
    it 'replaces matched elements with the html' do
      body = render([{ 'a' => '<h1>Test</h1>' }])
      expect([body.at('a'), body.at('h1').text]).to eq([nil, 'Test'])
    end

    it 'leaves other elements alone' do
      expect(render([{ 'a' => '<h1>Test</h1>' }]).at('p#p').inner_html).to eq('<i>1</i><i>2</i>')
    end
  end

  describe 'hash rules' do
    it 'applies a rule to every selector of an array key' do
      body = render([{ ['a.link', 'p#p'] => { 'name' => 'span' } }])
      expect(body.css('span').map { |n| n['class'] || n['id'] }).to eq(%w(link p))
    end

    it 'renames the tag and keeps attributes and children' do
      span = render([{ 'a' => { 'name' => 'span' } }]).at('span')
      expect([span['href'], span.text]).to eq(['/x', 'A'])
    end

    describe 'props' do
      it 'sets a plain value' do
        expect(render([{ 'a' => { 'props' => { 'target' => '_blank' } } }]).at('a')['target'])
          .to eq('_blank')
      end

      it 'replaces an existing value' do
        expect(render([{ 'a' => { 'props' => { 'title' => 'Good' } } }]).at('a')['title'])
          .to eq('Good')
      end

      it 'rewrites a value with a [pattern, replacement] pair' do
        rule = { 'a' => { 'props' => { 'class' => ['(^.*$)', '\0 ext-link'] } } }
        expect(render([rule]).at('a')['class']).to eq('link ext-link')
      end

      it 'applies a pattern to a missing attribute as empty string' do
        rule = { 'p' => { 'props' => { 'class' => ['^$', 'new'] } } }
        expect(render([rule]).at('p')['class']).to eq('new')
      end

      it 'joins a hash value into a style string' do
        rule = { 'a' => { 'props' => { 'style' => { 'color' => 'red', 'font-size' => '1.2em' } } } }
        expect(render([rule]).at('a')['style']).to eq('color: red;font-size: 1.2em')
      end

      it 'removes an attribute set to nil' do
        expect(render([{ 'a' => { 'props' => { 'title' => nil } } }]).at('a').key?('title'))
          .to be false
      end
    end

    describe 'children' do
      def children_of(rule_children)
        render([{ 'p' => { 'children' => rule_children } }]).at('p').inner_html
      end

      it 'replaces the inner html with a string' do
        expect(children_of('<b>x</b>')).to eq('<b>x</b>')
      end

      it 'replaces the inner html with text' do
        expect(children_of("I'm a title!")).to eq("I'm a title!")
      end

      it 'empties the element when children is nil' do
        expect(children_of(nil)).to eq('')
      end

      it 'appends children after a leading nil' do
        expect(children_of([nil, '<b>x</b>'])).to eq('<i>1</i><i>2</i><b>x</b>')
      end

      it 'prepends children before a trailing nil' do
        expect(children_of(['<b>x</b>', nil])).to eq('<b>x</b><i>1</i><i>2</i>')
      end

      it 'wraps existing children around a middle nil' do
        expect(children_of(['<b>x</b>', nil, '<u>y</u>'])).to eq('<b>x</b><i>1</i><i>2</i><u>y</u>')
      end

      it 'replaces the inner html with a list without nil' do
        expect(children_of(['<b>x</b>', '<u>y</u>'])).to eq('<b>x</b><u>y</u>')
      end

      it 'creates elements from hashes with props and nested children' do
        child = { 'name' => 'span', 'props' => { 'k' => '1' },
                  'children' => [{ 'name' => 'b', 'children' => '<i>z</i>' }] }
        expect(children_of([child])).to eq('<span k="1"><b><i>z</i></b></span>')
      end

      it 'joins hash props of created elements into a style string' do
        child = { 'name' => 'span', 'props' => { 'style' => { 'color' => 'red' } } }
        expect(children_of([child])).to eq('<span style="color: red"></span>')
      end

      it 'fills an empty element' do
        body = render([{ 'p' => { 'children' => [nil, '<b>x</b>'] } }], '<p></p>')
        expect(body.at('p').inner_html).to eq('<b>x</b>')
      end
    end
  end

  describe 'wrap' do
    let(:table) { '<p>x</p><table><tr><td>1</td></tr></table>' }

    it 'wraps matched elements in a new element' do
      rule = { 'table' => { 'wrap' => { 'name' => 'div', 'props' => { 'class' => 'scroll', 'style' => { 'overflow-x' => 'auto' } } } } }
      body = render([rule], table)
      wrapper = body.at('table').parent
      expect([wrapper.name, wrapper['class'], wrapper['style']]).to eq(['div', 'scroll', 'overflow-x: auto'])
      expect(wrapper.children.map(&:name)).to eq(['table'])
      expect(body.children.map(&:name)).to eq(%w(p div))
    end

    it 'takes the wrapper as html' do
      body = render([{ 'table' => { 'wrap' => '<div class="scroll"></div>' } }], table)
      expect(body.at('div.scroll > table')).not_to be_nil
    end

    it 'wraps after renaming and setting props' do
      rule = { 'i' => { 'name' => 'b', 'props' => { 'class' => 'x' }, 'wrap' => { 'name' => 'span' } } }
      body = render([rule])
      expect(body.at('p#p').inner_html).to eq('<span><b class="x">1</b></span><span><b class="x">2</b></span>')
    end

    it 'wraps each matched element on its own' do
      body = render([{ 'table' => { 'wrap' => { 'name' => 'div' } } }], table + table)
      expect(body.css('div > table').size).to eq(2)
      expect(body.css('div').size).to eq(2)
    end

    it 'leaves elements alone and warns without a wrapper element' do
      body = nil
      expect(logged { body = render([{ 'table' => { 'wrap' => 'just text' } }], table) }).to match(/wrap.*element/)
      expect(body.at('table').parent.name).to eq('body')
    end
  end

  describe 'without rules' do
    it 'returns the content unchanged' do
      processor = processor_with([])
      html = html_page(sample_body)
      expect(processor.on_handle_html(html)).to equal(html)
    end
  end

  describe 'handled flag' do
    it 'is set when a rule matched' do
      render([{ 'a' => '<b>x</b>' }])
      expect(@processor.handled).to be true
    end

    it 'is not set when no rule matched' do
      render([{ 'h1#none' => '<b>x</b>' }])
      expect(@processor.handled).to be false
    end
  end

  describe 'skip check' do
    it 'applies only with css rules configured' do
      expect([processor_with([]), processor_with([{ 'a' => {} }])].map { |p| p.html_may_apply?('<p>') })
        .to eq([false, true])
    end
  end
end
