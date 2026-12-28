# frozen_string_literal: true

require 'open3'
require 'tmpdir'
require 'fileutils'

# Builds spec/fixtures/site with the real `jekyll build` command and
# compares every generated html file to spec/fixtures/expected.
#
# After an intended change in output, regenerate the expected files with
#
#   UPDATE_SNAPSHOTS=1 bundle exec rspec spec/e2e
#
# and review the diff of spec/fixtures/expected before committing.
#
# Run the rest of the suite without these with `rspec --tag "~e2e"`.
RSpec.describe 'jekyll build of the fixture site', :e2e do
  root = File.expand_path('../..', __dir__)
  source = File.join(root, 'spec/fixtures/site')
  expected_dir = File.join(root, 'spec/fixtures/expected')
  expected_files = Dir.glob('**/*.html', base: expected_dir).sort

  update = ENV['UPDATE_SNAPSHOTS'] == '1'

  before(:all) do
    # The expected files are generated with Jekyll 4 and the HTML5 parser;
    # other combinations produce slightly different, equally valid markup.
    unless Jekyll::VERSION.start_with?('4.') && Jekyll::Spaceship::Html.html5?
      skip 'golden files are generated with Jekyll 4 and the HTML5 parser'
    end

    @destination = Dir.mktmpdir('spaceship-e2e')
    @stdout, @stderr, @status = Open3.capture3(
      'bundle', 'exec', 'jekyll', 'build',
      '--source', source, '--destination', @destination,
      chdir: root
    )
    @actual_files = Dir.glob('**/*.html', base: @destination).sort

    if update && @status.success?
      FileUtils.rm_rf(expected_dir)
      @actual_files.each do |file|
        target = File.join(expected_dir, file)
        FileUtils.mkdir_p(File.dirname(target))
        FileUtils.cp(File.join(@destination, file), target)
      end
    end
  end

  after(:all) { FileUtils.remove_entry(@destination) if @destination }

  def diff(expected, actual)
    out, = Open3.capture2('diff', '-u', '--label', 'expected', '--label', 'actual', expected, actual)
    out
  end

  it 'builds successfully' do
    expect(@status).to be_success, "jekyll build failed:\n#{@stdout}\n#{@stderr}"
  end

  it 'generates exactly the expected html files' do
    expect(@actual_files).to eq(update ? @actual_files : expected_files)
  end

  expected_files.each do |file|
    it "renders #{file} as expected" do
      expected = File.join(expected_dir, file)
      actual = File.join(@destination, file)
      expect(File.exist?(actual)).to be(true), "#{file} was not generated"
      expect(File.read(actual)).to eq(File.read(expected)),
                                   "#{file} differs from the expected output " \
                                   "(UPDATE_SNAPSHOTS=1 to accept):\n#{diff(expected, actual)}"
    end
  end
end
