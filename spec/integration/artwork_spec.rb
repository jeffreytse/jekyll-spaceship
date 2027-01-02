# frozen_string_literal: true

# A real build converting the card to PNG with rsvg-convert, when it is
# installed
RSpec.describe 'artwork (artwork-processor)' do
  include SiteHelpers

  converter = ENV.fetch('PATH', '').split(File::PATH_SEPARATOR)
                 .map { |dir| File.join(dir, 'rsvg-convert') }.find { |bin| File.executable?(bin) }

  after { @built&.cleanup }

  it 'writes a 1200x630 PNG card and SVG artworks', skip: (converter ? false : 'rsvg-convert is not installed') do
    @built = build_site(
      { '_posts/2024-01-01-a.md' => "---\nlayout: default\ntitle: 使用 Jekyll 构建个人博客的完整指南\n---\nBody.\n" },
      config: { 'title' => 'My blog',
                'jekyll-spaceship' => { 'processors' => ['artwork'], 'artwork' => { 'command' => 'rsvg-convert' } } }
    )
    art = @built.site.posts.docs.first.data['artwork']
    card = File.join(@built.dir, '_site', art['card']['url'])
    expect(art['card']['type']).to eq('image/png')
    expect(Jekyll::Spaceship::ImageProcessor::ImageSize.read(card)).to eq([1200, 630])
    %w[background thumbnail].each do |name|
      expect(File.read(File.join(@built.dir, '_site', art[name]['url']))).to start_with('<svg')
    end
  end
end
