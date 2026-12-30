# frozen_string_literal: true

require 'yaml'

# README "Configuration": the documented defaults must match the code, so
# the README cannot silently drift from the plugin's real behaviour.
RSpec.describe 'Configuration (README)' do
  let(:readme_config) do
    readme = File.read(File.expand_path('../../README.md', __dir__))
    section = readme[/^## (?:\S+ )?Configuration\n(.*?)^## /m, 1]
    # short names (`mathjax:`) read as the full ones, as the plugin reads them
    Jekyll::Spaceship::Config.sections(YAML.safe_load(section[/```yml\n(.*?)```/m, 1])['jekyll-spaceship'])
  end

  def keys(names)
    Jekyll::Spaceship::Config.processors(names).map { |name| Jekyll::Spaceship::Register.processor_key(name) }
  end

  def defaults(klass)
    klass.config
  end

  # Every documented key/value must exist in the code defaults (the code
  # may have extra, undocumented keys).
  def documented_subset(documented, actual, path = [])
    documented.each_with_object([]) do |(key, value), diffs|
      current = path + [key]
      if value.is_a?(Hash) && actual[key].is_a?(Hash)
        diffs.concat(documented_subset(value, actual[key], current))
      elsif actual[key] != value
        diffs << "#{current.join('.')}: README=#{value.inspect} code=#{actual[key].inspect}"
      end
    end
  end

  it 'documents the default processors' do
    expect(keys(readme_config['processors']))
      .to eq(keys(Jekyll::Spaceship::Config::DEFAULT_CONFIG['processors']))
  end

  {
    'mathjax-processor' => 'MathjaxProcessor',
    'plantuml-processor' => 'PlantumlProcessor',
    'mermaid-processor' => 'MermaidProcessor',
    'emoji-processor' => 'EmojiProcessor'
  }.each do |section, klass|
    it "documents the #{section} defaults" do
      actual = defaults(Jekyll::Spaceship.const_get(klass))
      expect(documented_subset(readme_config[section], actual)).to eq([])
    end
  end

  it 'documents the media-processor defaults' do
    actual = defaults(Jekyll::Spaceship::MediaProcessor)
    expect(documented_subset(readme_config['media-processor'], actual)).to eq([])
  end

  it 'runs only the processors listed in `processors`' do
    doc = render_page(":smile:\n\n| a |\n|---|\n| 1 |\n", config: { 'processors' => ['table-processor'] })
    expect([doc.at('img.emoji'), doc.at('table')&.name]).to eq([nil, 'table'])
  end
end
