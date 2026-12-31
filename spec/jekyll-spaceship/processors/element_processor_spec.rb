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
    config = described_class.prepare_config(described_class.config.merge('css' => css))
    processor.instance_variable_set(:@config, config)
    processor
  end

  # The warnings given while the rules are read, once per config load.
  def warnings_for(css)
    logged { processor_with(css) }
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

      it 'sets an empty boolean attribute for true' do
        input = render([{ 'input' => { 'props' => { 'disabled' => true } } }], '<input>').at('input')
        expect([input.key?('disabled'), input['disabled']]).to eq([true, ''])
      end

      it 'removes the attribute for false' do
        input = render([{ 'input' => { 'props' => { 'disabled' => false } } }], '<input disabled>').at('input')
        expect(input.key?('disabled')).to be false
      end

      it 'sets a number as text' do
        expect(render([{ 'p' => { 'props' => { 'tabindex' => 0 } } }]).at('p')['tabindex']).to eq('0')
      end

      it 'adds a class by pattern without a leading space' do
        rule = { 'p' => { 'props' => { 'class' => ['(^.*$)', '\0 ext-link'] } } }
        expect(render([rule]).at('p')['class']).to eq('ext-link')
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

      it 'sets the props of created elements like those of matched ones' do
        child = { 'name' => 'input',
                  'props' => { 'title' => nil, 'hidden' => false, 'disabled' => true,
                               'class' => ['^$', 'a b'], 'tabindex' => 1 } }
        expect(children_of([child])).to eq('<input disabled="" class="a b" tabindex="1">')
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

  describe 'config validation' do
    it 'names the rule and key of an invalid selector' do
      expect { processor_with([{ 'p' => {} }, { 'div[' => '<b>x</b>' }]) }
        .to raise_error(Jekyll::Spaceship::ProcessorError, /css rule 2 \("div\["\): invalid selector "div\[": unexpected/)
    end

    it 'names the selector of an array key that is invalid' do
      expect { processor_with([{ ['a', 'p:::x'] => {} }]) }
        .to raise_error(Jekyll::Spaceship::ProcessorError, /css rule 1 \("a", "p:::x"\): invalid selector "p:::x"/)
    end

    it 'names the rule and prop of an invalid regex' do
      expect { processor_with([{ 'p' => { 'props' => { 'title' => ['(', 'x'] } } }]) }
        .to raise_error(Jekyll::Spaceship::ProcessorError, /css rule 1 \("p"\): props\.title: invalid pattern "\(":/)
    end

    it 'checks the regexes of created children' do
      rule = { 'p' => { 'children' => [{ 'name' => 'i', 'props' => { 'title' => ['[', 'x'] } }] } }
      expect { processor_with([rule]) }
        .to raise_error(Jekyll::Spaceship::ProcessorError, /css rule 1 \("p"\): children\[1\]\.props\.title: invalid pattern/)
    end

    it 'gives no warning for valid rules' do
      rule = { 'a' => { 'name' => 'span', 'props' => { 'class' => ['^$', 'x'], 'style' => { 'a' => 'b' } },
                        'children' => [nil, '<b>x</b>', { 'name' => 'i' }], 'wrap' => { 'name' => 'div' } } }
      expect(warnings_for([rule, { 'p' => '<b>y</b>' }])).to eq('')
    end

    {
      'a props pair of another length' => [{ 'p' => { 'props' => { 'title' => %w(a b c) } } },
                                           /css rule 1 \("p"\): props\.title: .*\[pattern, replacement\].*ignored/],
      'a rule value of another type' => [{ 'p' => 5 }, /css rule 1 \("p"\): .*ignored/],
      'a rule without a value' => ['p', /css rule 1 \("p"\): no value, ignored/],
      'a rule key without a value' => [{ 'p' => nil }, /css rule 1 \("p"\): no value, ignored/],
      'a child without a name' => [{ 'p' => { 'children' => [{ 'props' => { 'a' => 1 } }] } },
                                   /css rule 1 \("p"\): children\[1\] has no name, ignored/],
      'children for a void element' => [{ 'p' => { 'name' => 'img', 'children' => '<b>x</b>' } },
                                        /css rule 1 \("p"\): <img> is a void element.*children/],
      'children for a void child' => [{ 'p' => { 'children' => [{ 'name' => 'br', 'children' => 'x' }] } },
                                      /css rule 1 \("p"\): children\[1\]: <br> is a void element/],
      'more than one nil child' => [{ 'p' => { 'children' => [nil, '<b>x</b>', nil] } },
                                    /css rule 1 \("p"\): children: only one empty item.*first/],
      'an invalid tag name' => [{ 'p' => { 'name' => 'bad name' } }, /css rule 1 \("p"\): invalid tag name "bad name", rule ignored/],
      'an invalid child tag name' => [{ 'p' => { 'children' => [{ 'name' => '1x' }] } },
                                      /css rule 1 \("p"\): children\[1\]: invalid tag name "1x", ignored/],
      'props of another type' => [{ 'p' => { 'props' => 'x' } }, /css rule 1 \("p"\): props must be a mapping, ignored/],
    }.each do |shape, (rule, message)|
      it "warns about #{shape}" do
        expect(warnings_for([rule])).to match(message)
      end
    end

    it 'warns about css given as a mapping' do
      expect(warnings_for({ 'p' => { 'props' => { 'a' => 'b' } } })).to match(/css must be a list of rules.*ignored/)
    end

    it 'skips a rule without a value instead of failing' do
      expect(render(['p', { 'a' => { 'props' => { 'k' => 'v' } } }]).at('a')['k']).to eq('v')
    end

    it 'skips a rule with an invalid tag name' do
      expect(render([{ 'a' => { 'name' => 'bad name', 'props' => { 'k' => 'v' } } }]).at('a')['k']).to be_nil
    end

    it 'leaves the content of an element alone when no children were built' do
      expect(render([{ 'p' => { 'children' => [{ 'props' => { 'a' => 1 } }] } }]).at('p').inner_html)
        .to eq('<i>1</i><i>2</i>')
    end

    it 'leaves the content alone for a child hash without a name' do
      expect(render([{ 'p' => { 'children' => { 'props' => { 'a' => 1 } } } }]).at('p').inner_html)
        .to eq('<i>1</i><i>2</i>')
    end

    it 'places children around the first empty item only' do
      expect(render([{ 'p' => { 'children' => ['<b>x</b>', nil, '<u>y</u>', nil] } }]).at('p').inner_html)
        .to eq('<b>x</b><i>1</i><i>2</i><u>y</u>')
    end
  end

  describe 'selectors' do
    let(:list) { '<ul><li class="a">1</li><li>2</li><li>3</li></ul>' }

    it 'supports :nth-child' do
      body = render([{ 'li:nth-child(2)' => { 'props' => { 'class' => 'two' } } }], list)
      expect(body.css('li').map { |li| li['class'] }).to eq(['a', 'two', nil])
    end

    it 'supports :not' do
      body = render([{ 'li:not(.a)' => { 'props' => { 'title' => 'b' } } }], list)
      expect(body.css('li').map { |li| li['title'] }).to eq([nil, 'b', 'b'])
    end

    it 'matches elements in <head>' do
      @processor = processor_with([{ 'title' => { 'children' => 'New' } },
                                   { 'head' => { 'children' => [nil, '<meta name="a" content="b">'] } }])
      doc = process_html(@processor, '<p>x</p>')
      expect([doc.at('title').text, doc.at('head meta[name="a"]')&.[]('content')]).to eq(%w(New b))
    end
  end

  describe 'rule order' do
    it 'runs rules in order, each on the output of the ones before' do
      body = render([{ 'p' => '<span class="new">s</span>' }, { 'span.new' => { 'props' => { 'title' => 'seen' } } }])
      expect(body.at('span.new')['title']).to eq('seen')
    end

    it 'does not match elements a later rule creates' do
      body = render([{ 'span.new' => { 'props' => { 'title' => 'seen' } } }, { 'p' => '<span class="new">s</span>' }])
      expect(body.at('span.new').key?('title')).to be false
    end

    it 'no longer matches elements an earlier rule replaced' do
      body = render([{ 'a' => '<b>gone</b>' }, { 'a.link' => { 'props' => { 'title' => 'x' } } }])
      expect([body.at('a'), body.at('b').text]).to eq([nil, 'gone'])
    end

    it 'applies overlapping hash rules one after the other' do
      body = render([{ 'a' => { 'props' => { 'title' => 'first', 'k' => '1' } } },
                     { 'a.link' => { 'props' => { 'title' => 'second' } } }])
      expect(%w(title k).map { |attr| body.at('a')[attr] }).to eq(%w(second 1))
    end
  end

  describe 'void elements' do
    it 'renames to a void element, with a warning when children are given' do
      body = nil
      warnings = logged { body = render([{ 'a' => { 'name' => 'img', 'children' => '<b>x</b>' } }]) }
      expect([body.at('img')&.[]('href'), warnings]).to match(['/x', /<img> is a void element/])
    end

    it 'renames to a void element without a warning when no children are given' do
      body = nil
      warnings = logged { body = render([{ 'a' => { 'name' => 'img', 'props' => { 'src' => '/i.png' } } }]) }
      expect([body.at('img')['src'], warnings]).to eq(['/i.png', ''])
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
