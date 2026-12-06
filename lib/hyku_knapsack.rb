# frozen_string_literal: true

# Respect Hyku's default: HYRAX_FLEXIBLE is off unless set by the app (e.g. .env, docker-compose).
# Do not set ENV['HYRAX_FLEXIBLE'] here so downstream apps control it.

require "hyku_knapsack/version"
require "hyku_knapsack/engine"

# Disable include_metadata only when flexible mode is explicitly enabled.
ENV['HYRAX_DISABLE_INCLUDE_METADATA'] = 'true' if ENV['HYRAX_FLEXIBLE'] == 'true'

module HykuKnapsack
  # The work types listed in config/work_types.yml, for config/initializers/hyrax.rb to register
  def self.work_types(list = Engine.root.join('config', 'work_types.yml'))
    return [] unless File.exist?(list)

    (YAML.safe_load_file(list) || []).map(&:to_sym)
  end
end
