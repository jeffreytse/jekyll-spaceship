# frozen_string_literal: true

RSpec.describe Jekyll::Spaceship::Artwork::Seed do
  it 'gives the same title the same colours and shapes' do
    expect(described_class.for('Hello')).to eq(described_class.for('Hello'))
  end

  it 'gives different titles different colours' do
    colours = %w[Hello World Jekyll Spaceship].map { |title| described_class.for(title)['color'] }
    expect(colours.uniq.size).to eq(4)
  end

  it 'gives hex colours, an angle and shape positions in range' do
    seed = described_class.for('Hello')
    %w[color color2 color3 dark].each { |key| expect(seed[key]).to match(/\A#\h{6}\z/) }
    expect(seed['hue']).to be_between(0, 359)
    expect(seed['angle']).to be_between(0, 359)
    expect(seed['shapes'].size).to eq(3)
    seed['shapes'].each do |shape|
      expect([shape['x'], shape['y']]).to all(be_between(0, 1))
      expect(shape['r']).to be_between(0.2, 0.6)
    end
  end
end
