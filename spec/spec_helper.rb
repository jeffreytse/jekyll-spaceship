# frozen_string_literal: true

require 'jekyll'
require 'jekyll-spaceship'

# Load every processor class up front so specs can use them directly.
Dir[File.expand_path('../lib/jekyll-spaceship/processors/*.rb', __dir__)].sort.each do |file|
  require file
end

Dir[File.expand_path('support/**/*.rb', __dir__)].sort.each { |file| require file }

RSpec.configure do |config|
  config.expect_with :rspec do |expectations|
    expectations.include_chain_clauses_in_custom_matcher_descriptions = true
  end

  config.mock_with :rspec do |mocks|
    mocks.verify_partial_doubles = true
  end

  config.shared_context_metadata_behavior = :apply_to_host_groups

  # Run only `fit`/`fdescribe`/`focus: true` examples when present.
  config.filter_run_when_matching :focus

  # Enables `rspec --only-failures` and `rspec --next-failure`.
  config.example_status_persistence_file_path = 'spec/examples.txt'

  config.disable_monkey_patching!
  config.warnings = false

  config.default_formatter = 'doc' if config.files_to_run.one?

  # Random order surfaces specs that depend on shared (class level) state.
  # Reproduce a failing order with `rspec --seed <seed>`.
  config.order = :random
  Kernel.srand config.seed

  config.include SpaceshipHelpers
  config.include NetworkHelpers
end
