# frozen_string_literal: true

# This is a copy of the Hyrax work generate adapted for use in the Knapsack.
# example:
#   `bundle exec rails generate hyku_knapsack:work_resource WorkType`
#
# This will ensure the generated files get created in the knapsack and not the submodule
require 'rails/generators'
require 'rails/generators/model_helpers'

# rubocop:disable Metrics/ClassLength
class HykuKnapsack::WorkResourceGenerator < Rails::Generators::NamedBase
  # ActiveSupport can interpret models as plural which causes
  # counter-intuitive route paths. Pull in ModelHelpers from
  # Rails which warns users about pluralization when generating
  # new models or scaffolds.
  include Rails::Generators::ModelHelpers

  HYRAX_TEMPLATES = Hyrax::Engine.root.join('lib', 'generators', 'hyrax', 'work_resource', 'templates')

  # The knapsack's own templates win; Hyrax still supplies the controller,
  # metadata and spec templates.
  source_paths.push(File.expand_path('templates', __dir__))
  source_paths.push(HYRAX_TEMPLATES)

  argument :attributes, type: :array, default: [], banner: 'field:type field:type'

  class_option :flexible, type: :boolean, default: false,
                          desc: 'Generate for flexible metadata; skips the static schema YAML'

  def self.exit_on_failure?
    true
  end

  def validate_name
    return unless name.strip.casecmp("work").zero?
    raise Thor::MalformattedArgumentError,
          set_color("Error: A work resource with the name '#{name}' would cause name-space clashes. "\
                    "Please use a different name.", :red)
  end

  def banner
    if revoking?
      say_status("info", "DESTROYING VALKYRIE WORK MODEL: #{class_name}", :blue)
    else
      say_status("info", "GENERATING VALKYRIE WORK MODEL: #{class_name}", :blue)
    end
  end

  def create_controller
    return if class_name.ends_with? "Resource"

    template('controller.rb.erb', File.join('../app/controllers/hyrax', class_path, "#{plural_file_name}_controller.rb"))
  end

  def create_metadata_config
    return if flexible?

    template('metadata.yaml', File.join('../config/metadata/', "#{file_name}.yaml"))
    return if attributes.blank?
    gsub_file File.join('config/metadata/', "#{file_name}.yaml"),
              'attributes: {}',
              { 'attributes' => attributes.collect { |arg| [arg.name, { 'type' => arg.type.to_s }] }.to_h }.to_yaml
  end

  def create_model
    template('work.rb.erb', File.join('../app/models/', class_path, "#{file_name}.rb"))
  end

  def create_model_spec
    return unless rspec_installed?
    filepath = File.join('../spec/models/', class_path, "#{file_name}_spec.rb")
    template('work_spec.rb.erb', filepath)
    return if attributes.blank?
    inject_into_file filepath, after: /it_behaves_like 'a Hyrax::Work'\n/ do
      "\n  context 'includes schema defined metadata' do\n"\
      "#{attributes.collect { |arg| "    it { is_expected.to respond_to(:#{arg.name}) }\n" }.join}" \
      "  end\n"
    end
  end

  def create_form
    template('form.rb.erb', File.join('../app/forms/', class_path, "#{file_name}_form.rb"))
  end

  # Lists the type for config/initializers/hyrax.rb to register
  def register_work
    work_types = '../config/work_types.yml'
    path = File.expand_path(work_types, destination_root)
    return say_status('skip', "no #{work_types}; register #{class_name} in hyrax.rb", :yellow) unless File.exist?(path)

    entry = "- #{[*class_path, file_name].join('/').inspect}\n"
    entry = "\n#{entry}" unless revoking? || File.read(path).then { |list| list.empty? || list.end_with?("\n") }
    append_to_file work_types, entry
  end

  def create_indexer
    template('indexer.rb.erb', File.join('../app/indexers/', class_path, "#{file_name}_indexer.rb"))
  end

  def create_indexer_spec
    return unless rspec_installed?
    filepath = File.join('../spec/indexers/', class_path, "#{file_name}_indexer_spec.rb")
    template('indexer_spec.rb.erb', filepath)
  end

  def create_views
    create_file File.join('../app/views/hyrax', class_path, "#{plural_file_name}/_#{file_name}.html.erb") do
      "<%# This is a search result view %>\n" \
      "<%= render 'catalog/document', document: #{file_name}, document_counter: #{file_name}_counter  %>\n"
    end
  end

  def create_view_spec
    return unless rspec_installed?
    template('work.html.erb_spec.rb.erb',
             File.join('../spec/views/', class_path, "#{plural_file_name}/_#{file_name}.html.erb_spec.rb"))
  end

  def insert_hyku_works_controller_behavior
    controller = File.join('../app/controllers/hyrax', class_path, "#{plural_file_name}_controller.rb")
    insert_into_file controller, after: "include Hyrax::WorksControllerBehavior\n" do
      "    include Hyku::WorksControllerBehavior\n"
    end
  end

  def modifiy_indexer_spec
    indexer_spec = File.join('../spec/indexers/', class_path, "#{file_name}_indexer_spec.rb")
    # remove the let(:resource) { WorkType.new } line
    gsub_file indexer_spec, /let\(:resource\) { #{class_name}\.new }\n/, "let!(:resource) { Hyrax.persister.save(resource: #{class_name}.new) }\n"
  end

  private

  def flexible?
    options[:flexible]
  end

  # The ActiveFedora class a `<Name>Resource` is migrating from, if there is one.
  def af_model
    return unless class_name.end_with?('Resource')

    class_name.to_s.gsub('Resource', '').safe_constantize
  end

  def rspec_installed?
    defined?(RSpec) && defined?(RSpec::Rails)
  end

  def revoking?
    behavior == :revoke
  end
end
# rubocop:enable Metrics/ClassLength
