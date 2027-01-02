# frozen_string_literal: true

require 'yaml'
require 'tmpdir'
require 'fileutils'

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
    front = blocks.select { |block| block.key?('artwork') }
    expect(front.map { |block| block['artwork'] })
      .to eq([false, { 'background' => false, 'card' => '/images/my-card.png' },
              { 'style' => 'bold', 'color' => '#e11d48', 'thumbnail' => { 'style' => 'minimal' } }])
  end

  it 'has a style.yml example the styles read' do
    yaml = section[/```yaml\n# _artwork\/paper\/style.yml\n(.*?)```/m, 1]
    data = YAML.safe_load(yaml)
    expect(data.keys).to eq(%w[palette font_family surface title_size line_height char_width])
    Dir.mktmpdir do |dir|
      FileUtils.mkdir_p(File.join(dir, '_artwork/paper'))
      File.write(File.join(dir, '_artwork/paper/style.yml'), yaml)
      styles = Jekyll::Spaceship::Artwork::Styles.new(Struct.new(:source).new(dir), Jekyll::Spaceship::Artwork.logger)
      log = logged { expect(styles.settings('paper')['palette']['background']).to eq('#fffbeb') }
      expect(log).to be_empty
    end
  end

  it 'has a GitHub Actions workflow that is valid YAML' do
    workflow = blocks.find { |block| block.key?('jobs') && block['jobs'].is_a?(Hash) }
    steps = workflow['jobs']['build']['steps'].map { |step| step['run'] || step['uses'] }
    expect(steps).to include(a_string_including('librsvg2-bin fonts-noto-cjk fonts-noto-color-emoji'))
  end
end
