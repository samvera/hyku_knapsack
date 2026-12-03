# frozen_string_literal: true

require 'rails_helper'

# Flipflop reads only the host's config/features.rb; the engine appends the
# knapsack's (lib/hyku_knapsack/engine.rb). A knapsack flag that is not
# registered raises when code asks for it, and is missing from the admin
# Features page.
RSpec.describe 'knapsack feature flags' do
  let(:names) { KnapsackOverrides.feature_names }

  it 'are registered with Flipflop' do
    skip 'this knapsack declares no feature flags yet' if names.empty?

    registered = Flipflop.feature_set.features.map(&:key).map(&:to_sym)
    expect(registered).to include(*names)
  end

  describe 'on the admin Features page', type: :feature do
    let(:admin) { create(:admin) }

    it 'are listed' do
      skip 'this knapsack declares no feature flags yet' if names.empty?

      login_as admin
      visit '/admin/features'

      names.each { |name| expect(page).to have_content(Flipflop.feature_set.feature(name).title) }
    end
  end
end
