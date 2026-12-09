# frozen_string_literal: true

require 'rails_helper'

# config/initializers/knapsack_authorities.rb makes Questioning Authority read
# config/authorities from the knapsack as well as from Hyku, with the knapsack's
# file winning when both have one of the same name. These are the files behind
# the form dropdowns and autocomplete fields, so a lost override shows the
# wrong choices without any error.
RSpec.describe 'knapsack local authorities', type: :request, singletenant: true do
  def terms_from(file)
    YAML.load_file(file).fetch('terms', []).map { |term| term.fetch('term', term['id']).to_s }
  end

  def served_labels(name)
    get "/authorities/terms/local/#{name}"
    expect(response).to have_http_status(:ok)
    JSON.parse(response.body).map { |term| term['label'].to_s }
  end

  it 'serves every term of every knapsack authority' do
    names = KnapsackOverrides.authorities
    skip 'this knapsack has no local authorities yet' if names.empty?

    expect(Qa::Authorities::Local.names).to include(*names)

    missing = names.flat_map do |name|
      expected = terms_from(KnapsackOverrides.root.join('config', 'authorities', "#{name}.yml"))
      (expected - served_labels(name)).map { |term| "#{name}: #{term}" }
    end

    expect(missing).to be_empty, "knapsack terms the authorities endpoint does not serve:\n#{missing.first(25).join("\n")}"
  end

  # Overrides one of Hyku's authorities for one example, so the mechanism stays
  # covered while the knapsack overrides none.
  describe "an authority Hyku also defines" do
    let(:name) { 'rights_statements' }
    let(:marker) { 'Knapsack rights statement' }
    let(:content) { { 'terms' => [{ 'id' => 'http://example.com/knapsack', 'term' => marker, 'active' => true }] }.to_yaml }

    # The suite seeds every vocabulary into the database before it starts, and Hyku
    # serves a seeded vocabulary from there instead of from its file.
    before { Qa::LocalAuthority.where(name:).destroy_all }

    it "is what seeding loads" do
      skip 'this Hyku serves vocabularies from their files only' unless defined?(LocalVocabularyService)

      KnapsackOverrides.with_file("config/authorities/#{name}.yml", content) do
        LocalVocabularyService.seed!
        expect(served_labels(name)).to eq [marker]
      end
    end

    it "replaces Hyku's file" do
      expect(Rails.root.join('config', 'authorities', "#{name}.yml")).to exist

      KnapsackOverrides.with_file("config/authorities/#{name}.yml", content) do
        expect(Qa::Authorities::Local.subauthority_for(name).all.map { |term| term[:label] }).to eq [marker]
        expect(served_labels(name)).to eq [marker]
      end
    end
  end
end
