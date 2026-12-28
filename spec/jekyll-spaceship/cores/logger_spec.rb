# frozen_string_literal: true

RSpec.describe Jekyll::Spaceship::Logger do
  topic = 'Jekyll Spaceship:'

  it 'writes info, debug and warnings through Jekyll.logger' do
    expect(Jekyll.logger).to receive(:info).with(topic, 'i')
    expect(Jekyll.logger).to receive(:debug).with(topic, 'd')
    expect(Jekyll.logger).to receive(:warn).with(topic, 'w')
    described_class.info('i')
    described_class.debug('d')
    described_class.warn('w')
  end

  it 'prefixes messages with its namespace' do
    expect(Jekyll.logger).to receive(:warn).with(topic, '[TableProcessor] w')
    described_class.new('TableProcessor').warn('w')
  end

  it 'writes messages as they are without a namespace' do
    expect(Jekyll.logger).to receive(:debug).with(topic, 'plain')
    described_class.new.debug('plain')
  end

  it 'keeps log as an alias of info' do
    expect(Jekyll.logger).to receive(:info).with(topic, '[X] l').once
    described_class.new('X').log('l')
  end

  it 'shows the banner only once per process' do
    described_class.instance_variable_set(:@displayed, nil)
    expect(Jekyll.logger).to receive(:info).with(topic, /Jekyll-Spaceship/).once
    allow(Jekyll.logger).to receive(:info).with(topic, anything)
    2.times { described_class.display_info }
  end

  describe 'a quiet build' do
    include SiteHelpers

    after(:all) { Jekyll::Spaceship::Manager.class_variable_set(:@@_processors, []) }

    it 'prints nothing for each page' do
      built = nil
      expect do
        built = build_site({ 'index.md' => "---\nlayout: default\n---\nHi :smile:\n\n| a |\n|---|\n| 1 |\n" })
      end.not_to output(/\[(Emoji|Table)Processor\]/).to_stdout_from_any_process
    ensure
      built&.cleanup
    end
  end
end
