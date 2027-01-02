# frozen_string_literal: true

require 'yaml'

# README "Artwork": the documented defaults match the code, and every
# example is valid config.
RSpec.describe 'Artwork (README)' do
  include LogHelpers

  let(:section) do
    readme = File.read(File.expand_path('../../README.md', __dir__))
    readme[/<!-- #region artwork -->\n(.*?)<!-- #endregion artwork -->/m, 1]
  end

  # the config and front matter examples (not the CI step)
  let(:blocks) { section.scan(/```yml\n(.*?)```/m).map { |(yml)| YAML.safe_load(yml) }.grep(Hash) }

  def options(block)
    Jekyll::Spaceship::Config.sections(block['jekyll-spaceship'])['artwork-processor']
  end

  it 'documents the defaults' do
    documented = options(blocks.find { |block| options(block).to_h.key?('output_dir') })
    expect(documented).to eq(Jekyll::Spaceship::ArtworkProcessor.config.reject { |key, _| key == 'font_family' })
  end

  it 'has examples that are valid config' do
    settings = blocks.select { |block| block.key?('jekyll-spaceship') }.filter_map { |block| options(block) }
    expect(settings).not_to be_empty
    log = logged { settings.each { |options| build_processor(Jekyll::Spaceship::ArtworkProcessor, options) } }
    expect(log).to be_empty
  end

  it 'has front matter examples that are mappings or false' do
    front = blocks.reject { |block| block.key?('jekyll-spaceship') }
    expect(front.map { |block| block['artwork'] }).to eq([false, { 'background' => false, 'card' => '/images/my-card.png' }])
  end
end
