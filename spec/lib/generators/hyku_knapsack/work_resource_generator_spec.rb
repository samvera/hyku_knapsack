# frozen_string_literal: true

require 'rails_helper'
require HykuKnapsack::Engine.root.join('lib/generators/hyku_knapsack/work_resource/work_resource_generator').to_s

RSpec.describe HykuKnapsack::WorkResourceGenerator do
  # The generator writes relative to '../', so the knapsack root is the parent
  # of its destination. Give it a throwaway pair of directories.
  let(:knapsack) { Dir.mktmpdir }
  let(:destination) { File.join(knapsack, 'hyrax-webapp') }
  let(:static_schema) { File.join(knapsack, 'config', 'metadata', 'thing.yaml') }

  after { FileUtils.remove_entry(knapsack) }

  def generate(action, name: 'Thing', args: [], behavior: :invoke)
    generator = described_class.new([name], args, destination_root: destination, behavior:)
    generator.shell.mute { generator.public_send(action) }
  end

  def written(path)
    File.read(File.join(knapsack, path))
  end

  describe 'the static schema' do
    it 'is written by default' do
      generate(:create_metadata_config)

      expect(File).to exist(static_schema)
    end

    it 'is skipped when generating for flexible metadata' do
      generate(:create_metadata_config, args: ['--flexible'])

      expect(File).not_to exist(static_schema)
    end
  end

  describe 'the model' do
    before { generate(:create_model) }

    it 'guards the schema includes at runtime rather than at generation' do
      expect(written('app/models/thing.rb')).to include 'if Hyrax.config.work_include_metadata?'
    end

    it 'includes the Hyku behavior the knapsack expects' do
      expect(written('app/models/thing.rb')).to include('include Hyrax::NestedWorks')
        .and include('prepend OrderAlready.for(:creator)')
    end

    it 'includes each module exactly once' do
      occurrences = written('app/models/thing.rb').scan('include Hyrax::ArResource').size

      expect(occurrences).to eq 1
    end

    it 'omits the lazy migration when there is no ActiveFedora counterpart' do
      expect(written('app/models/thing.rb')).not_to include 'ValkyrieLazyMigration'
    end
  end

  describe 'the model for a Resource that migrates from ActiveFedora' do
    it 'declares the lazy migration' do
      generate(:create_model, name: 'GenericWorkResource')

      expect(written('app/models/generic_work_resource.rb'))
        .to include 'Hyrax::ValkyrieLazyMigration.migrating(self, from: GenericWork)'
    end
  end

  describe 'the form' do
    before { generate(:create_form) }

    it 'inherits from the Valkyrie resource form' do
      expect(written('app/forms/thing_form.rb')).to include 'class ThingForm < Hyrax::Forms::ResourceForm(Thing)'
    end

    it 'keeps the flexible metadata hook Hyrax generates' do
      expect(written('app/forms/thing_form.rb')).to include 'check_if_flexible(Thing)'
    end
  end

  describe 'the work type list' do
    let(:work_types) { 'config/work_types.yml' }
    let(:template_list) { HykuKnapsack::Engine.root.join(work_types).read }

    before do
      FileUtils.mkdir_p(File.join(knapsack, 'config'))
      File.write(File.join(knapsack, work_types), template_list)
    end

    it 'gains the type' do
      generate(:register_work)

      expect(written(work_types)).to eq "#{template_list}- \"thing\"\n"
    end

    it 'gains the type once when the generator runs again' do
      2.times { generate(:register_work) }

      expect(written(work_types)).to eq "#{template_list}- \"thing\"\n"
    end

    it 'gains a namespaced type by its path' do
      generate(:register_work, name: 'Abc::Thing')

      expect(written(work_types)).to eq "#{template_list}- \"abc/thing\"\n"
    end

    it 'loses only the type when the generator is revoked' do
      generate(:register_work)
      generate(:register_work, name: 'ThingTwo')
      generate(:register_work, behavior: :revoke)

      expect(written(work_types)).to eq "#{template_list}- \"thing_two\"\n"
    end

    it 'gains the type on its own line when the list does not end with a newline' do
      File.write(File.join(knapsack, work_types), '- article')
      generate(:register_work)

      expect(written(work_types)).to eq "- article\n- \"thing\"\n"
    end

    it 'gains a type whose name YAML would otherwise read as a value' do
      generate(:register_work, name: 'On')

      expect(HykuKnapsack.work_types(File.join(knapsack, work_types))).to end_with(:on)
    end
  end

  describe 'a knapsack without the work type list' do
    it 'is left without one' do
      generate(:register_work)

      expect(File).not_to exist(File.join(knapsack, 'config/work_types.yml'))
    end
  end

  describe 'the indexer' do
    before { generate(:create_indexer) }

    it 'inherits from the Valkyrie work indexer' do
      expect(written('app/indexers/thing_indexer.rb')).to include 'class ThingIndexer < Hyrax::ValkyrieWorkIndexer'
    end

    it 'includes Hyku indexing' do
      expect(written('app/indexers/thing_indexer.rb')).to include 'include HykuIndexing'
    end
  end
end
