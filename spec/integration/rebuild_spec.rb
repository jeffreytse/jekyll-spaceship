# frozen_string_literal: true

RSpec.describe 'building more than once in the same process' do
  include SiteHelpers

  page = "---\nlayout: default\n---\nHi :smile:\n\n| a | b |\n|---|---|\n| 1 ||\n"

  def emoji_config(css_class)
    { 'jekyll-spaceship' => { 'emoji-processor' => { 'css' => { 'class' => css_class } } } }
  end

  def self.processor_count
    Jekyll::Spaceship::Manager.class_variable_get(:@@_processors).size
  end

  # The second build below leaves extra processors registered.
  after(:all) { Jekyll::Spaceship::Manager.class_variable_set(:@@_processors, []) }

  context 'when the same site is processed again' do
    before(:all) do
      @built = build_site({ 'index.md' => page })
      @first_output = @built.output('index.html')
      @built.site.process
    end

    after(:all) { @built.cleanup }

    it 'produces the same output' do
      expect(@built.output('index.html')).to eq(@first_output)
    end

    it 'replaces each emoji once' do
      expect(@built.html('index.html').css('img.emoji').size).to eq(1)
    end
  end

  context 'when a second site is created' do
    before(:all) do
      @first = build_site({ 'index.md' => page }, config: emoji_config('first'))
      @first_count = self.class.processor_count
      @second = build_site({ 'index.md' => page }, config: emoji_config('second'), reset: false)
      @second_count = self.class.processor_count
    end

    after(:all) do
      @first.cleanup
      @second.cleanup
    end

    it 'does not register the processors again' do
      pending 'known bug: Config.load runs on every site after_init and ' \
              'Register.use -> Manager.add appends a new set of processors'
      expect(@second_count).to eq(@first_count)
    end

    it 'uses the config of the second site' do
      pending 'known bug: processors registered for the first site keep its ' \
              'config and process the pages of the second site first'
      expect(@second.html('index.html').at('img')['class']).to eq('second')
    end

    it 'still builds the first site with its own config' do
      expect(@first.html('index.html').at('img')['class']).to eq('first')
    end
  end
end
