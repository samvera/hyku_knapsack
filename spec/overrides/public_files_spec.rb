# frozen_string_literal: true

require 'rails_helper'

# Rails serves only the host's public/; the engine adds the knapsack's
# (lib/hyku_knapsack/engine.rb). Without it a file the knapsack ships there,
# such as a generated IIIF viewer, 404s.
RSpec.describe 'knapsack public files', type: :request do
  it 'are served at their path' do
    files = KnapsackOverrides.public_files
    skip 'this knapsack ships no public files yet' if files.empty?

    unserved = files.reject do |file|
      get "/#{file.delete_prefix('public/')}"
      response.status == 200 && response.body.b == KnapsackOverrides.root.join(file).binread
    end

    expect(unserved).to be_empty
  end

  # Serves a file for one example, so the middleware stays covered while the
  # knapsack ships none.
  it 'serves a file added to the knapsack public directory' do
    KnapsackOverrides.with_file('public/knapsack-public-files-spec.txt', "served from the knapsack\n") do
      get '/knapsack-public-files-spec.txt'

      expect(response).to have_http_status(:ok)
      expect(response.body).to eq "served from the knapsack\n"
    end
  end
end
