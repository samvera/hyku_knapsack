# frozen_string_literal: true

require 'rails_helper'
require HykuKnapsack::Engine.root.join('lib/generators/hyku_knapsack/work_resource/work_resource_generator').to_s

RSpec.describe 'A work type generated under flexible metadata' do
  let(:knapsack) { Dir.mktmpdir }
  let(:loader) { Zeitwerk::Loader.new }
  let(:boot_profile) { profile_with_generic_work_properties(except: 'creator') }
  let(:tenant_profile) { profile_with_generic_work_properties }

  def profile_with_generic_work_properties(except: nil)
    YAML.safe_load_file(Rails.root.join('config', 'metadata_profiles', 'm3_profile.yaml')).tap do |profile|
      profile['classes']['GeneratedThing'] = { 'display_label' => 'Generated Thing' }
      profile['properties'].each do |name, property|
        classes = property.dig('available_on', 'class')
        classes << 'GeneratedThing' if name != except && classes&.include?('GenericWorkResource')
      end
    end
  end

  before do
    allow(Hyrax.config).to receive(:flexible?).and_return(true)
    allow(Hyrax.config).to receive(:work_include_metadata?).and_return(false)
    allow(Hyrax::FlexibleSchema).to receive(:find_by).and_return(Hyrax::FlexibleSchema.create(profile: boot_profile))

    generator = HykuKnapsack::WorkResourceGenerator.new(['GeneratedThing'], ['--flexible'],
                                                        destination_root: File.join(knapsack, 'hyrax-webapp'))
    generator.shell.mute { %i[create_model create_form create_indexer].each { |step| generator.public_send(step) } }

    Hyrax.config.flexible_classes << 'GeneratedThing'
    %w[models forms indexers].each { |dir| loader.push_dir(File.join(knapsack, 'app', dir)) }
    loader.setup
    loader.eager_load

    allow(Hyrax::FlexibleSchema).to receive(:find_by).and_return(Hyrax::FlexibleSchema.create(profile: tenant_profile))
  end

  after do
    loader.unload
    loader.unregister
    Hyrax.config.flexible_classes.delete('GeneratedThing')
    FileUtils.remove_entry(knapsack)
  end

  let(:work) { GeneratedThing.new(title: ['A generated work']) }

  it 'stores creators with their entered positions' do
    work.creator = %w[Zora Amos]

    expect(work.attributes[:creator]).to eq %w[0~Zora 1~Amos]
    expect(work.creator).to eq %w[Zora Amos]
  end

  it 'splits PDFs into works of its own type' do
    expect(work.iiif_print_config.pdf_split_child_model).to eq GeneratedThing
  end

  it 'indexes the fields Hyku searches and sorts on' do
    document = GeneratedThingIndexer.new(resource: Hyrax.persister.save(resource: work)).to_solr

    expect(document).to include('generic_type_sim' => ['Work'], 'title_ssi' => be_present)
  end

  it 'validates video embeds on its form' do
    expect(GeneratedThingForm).to be < VideoEmbedBehavior::Validation
  end
end
