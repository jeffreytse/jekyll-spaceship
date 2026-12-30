# frozen_string_literal: true

RSpec.describe Jekyll::Spaceship::Paginate::TagHelpers do
  # A tag with the helpers, as {% pagination %} and {% list_nav %} use them
  let(:tag_class) do
    Class.new(Liquid::Tag) do
      include Jekyll::Spaceship::Paginate::TagHelpers

      def initialize(name, markup, tokens)
        super
        read_arguments(markup, %w[previous next])
      end

      public :arguments, :data_labels
    end
  end

  def tag(markup)
    tag_class.parse('helper', markup, Liquid::Tokenizer.new(''), Liquid::ParseContext.new)
  end

  def site(data, lang = nil)
    instance_double(Jekyll::Site, data: { 'pagination' => data }, config: { 'lang' => lang })
  end

  describe '#arguments' do
    it 'evaluates the arguments on the page, leaving out those without a value' do
      context = Liquid::Context.new({ 'page' => { 'older' => 'Older' } })
      expect(tag('previous: "Newer", next: page.older').arguments(context)).to eq('previous' => 'Newer', 'next' => 'Older')
      expect(tag('next: page.missing').arguments(context)).to eq({})
    end

    it 'warns of unknown options, by the name of the tag' do
      expect(Jekyll.logger).to receive(:warn).with(anything, /\{% helper %\}: unknown option `colour` is ignored/)
      tag('colour: "red"')
    end
  end

  describe '#data_labels' do
    let(:data) do
      { 'previous' => 'Newer', 'window' => 1, 'next' => 3, 'fr' => { 'previous' => 'Récents' },
        'list_nav' => { 'next' => 'On' }, 'de' => { 'list_nav' => { 'next' => 'Weiter' } } }
    end

    it 'keeps the string labels of the names given, the language winning' do
      labels = tag('').data_labels(site(data), { 'lang' => 'fr' }, %w[previous next window])
      expect(labels).to eq('previous' => 'Récents')
    end

    it 'reads the labels under a key, in the site language' do
      expect(tag('').data_labels(site(data, 'de'), {}, %w[next], 'list_nav')).to eq('next' => 'Weiter')
      expect(tag('').data_labels(site(data), {}, %w[next], 'list_nav')).to eq('next' => 'On')
    end

    it 'has none without pagination data' do
      expect(tag('').data_labels(site(nil), {}, %w[next])).to eq({})
    end
  end

  describe Jekyll::Spaceship::Paginate::TagHelpers::Escape do
    it 'gives the modules that extend it a private h' do
      escaper = Module.new { extend Jekyll::Spaceship::Paginate::TagHelpers::Escape }
      expect(escaper.send(:h, '<a & "b">')).to eq('&lt;a &amp; &quot;b&quot;&gt;')
      expect(escaper).not_to respond_to(:h)
    end
  end
end

RSpec.describe Jekyll::Spaceship::Paginate::Styles do
  it 'adds the dark colours always, as the system, or not at all' do
    expect(described_class.nav('pagination', :off)).not_to include('#0d1117')
    expect(described_class.nav('pagination', :on)).to include('.pagination{--pagination-border:#3d444d;')
    expect(described_class.nav('pagination', :on)).not_to include('prefers-color-scheme')
    expect(described_class.list_nav('list-nav', :auto)).to include('@media (prefers-color-scheme:dark){.list-nav{')
    expect(described_class.list(:auto)).to include('@media (prefers-color-scheme:dark){:root.spaceship-page')
  end

  it 'styles the more button within the navigation' do
    expect(described_class.nav('feed', :off)).to include(described_class.more('feed'))
  end

  it 'gives each nav its own class' do
    expect(described_class.list_nav('series', :off)).to start_with('.series{--series-border:#d1d9e0;')
  end
end
