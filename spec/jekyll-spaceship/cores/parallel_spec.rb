# frozen_string_literal: true

RSpec.describe Jekyll::Spaceship::Parallel do
  def with_setting(value)
    store = Jekyll::Spaceship::Config.class_variable_get(:@@store)
    Jekyll::Spaceship::Config.class_variable_set(:@@store, store.merge('parallel' => value))
    yield
  ensure
    Jekyll::Spaceship::Config.class_variable_set(:@@store, store)
  end

  describe '.workers' do
    it 'is off unless asked for' do
      [nil, false, 0, 1, '1'].each do |value|
        expect(with_setting(value) { described_class.workers }).to eq(0), value.inspect
      end
    end

    it 'uses every processor for true' do
      allow(Etc).to receive(:nprocessors).and_return(6)
      expect(with_setting(true) { described_class.workers }).to eq(6)
    end

    it 'takes a worker count' do
      expect(with_setting(3) { described_class.workers }).to eq(3)
      expect(with_setting('4') { described_class.workers }).to eq(4)
    end

    it 'is off without fork' do
      allow(described_class).to receive(:supported?).and_return(false)
      expect(with_setting(4) { described_class.workers }).to eq(0)
    end

    it 'is off on a single processor machine' do
      allow(Etc).to receive(:nprocessors).and_return(1)
      expect(with_setting(true) { described_class.workers }).to eq(0)
    end
  end

  describe '.split' do
    page = Struct.new(:output)

    it 'balances slices by page size, largest pages first' do
      items = [10, 1, 7, 3, 3].map { |size| [[page.new('x' * size), :pages], size] }
      slices = described_class.split(items, 2)
      sizes = slices.map { |slice| slice.sum(&:last) }
      expect(sizes.sum).to eq(24)
      # largest first: no slice exceeds another by more than its last page
      expect(sizes.max - sizes.min).to be <= 3
    end

    it 'leaves out empty slices' do
      items = [[[page.new('x'), :pages], 0]]
      expect(described_class.split(items, 3).size).to eq(1)
    end
  end

  describe '.collect' do
    it 'reports a worker that died without an answer' do
      reader, writer = IO.pipe
      pid = Process.fork { exit!(3) }
      writer.close
      expect { described_class.collect(reader, pid) }
        .to raise_error(Jekyll::Spaceship::ProcessorError, /parallel worker #{pid} exited/)
    end

    it 'reports errors other than processor errors' do
      reader, writer = IO.pipe
      writer.write(Marshal.dump([:error, 'NoMemoryError', 'gone', []]))
      writer.close
      pid = Process.fork { exit!(0) }
      expect { described_class.collect(reader, pid) }
        .to raise_error(Jekyll::Spaceship::ProcessorError, 'parallel worker failed: NoMemoryError: gone')
    end
  end
end
