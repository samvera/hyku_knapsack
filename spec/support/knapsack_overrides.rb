# frozen_string_literal: true

# Finds what this knapsack overrides, so the specs in spec/overrides cover every
# override a knapsack adds without anyone listing it. A spec whose list comes
# back empty skips, which is what the template knapsack does.
module KnapsackOverrides
  module_function

  def root
    HykuKnapsack::Engine.root
  end

  # Paths relative to the knapsack root, sorted, without .keep files.
  def files(*globs)
    globs.flat_map { |glob| root.glob(glob) }
         .select(&:file?)
         .reject { |path| path.basename.to_s == '.keep' }
         .map { |path| path.relative_path_from(root).to_s }
         .sort
  end

  # Templates under app/views that stand in for one of the host's. The engine's
  # own layout (layouts/hyku_knapsack) is the engine's, not an override.
  def views
    files('app/views/**/*').reject { |path| path.start_with?('app/views/layouts/hyku_knapsack/') }
  end

  def authorities
    files('config/authorities/*.yml').map { |path| File.basename(path, '.yml') }
  end

  def decorators
    files('app/**/*_decorator*.rb', 'lib/**/*_decorator*.rb')
  end

  def public_files
    files('public/**/*')
  end

  def metadata_schemas
    files('config/metadata/*.yaml').map { |path| File.basename(path, '.yaml') }
  end

  # Work types the knapsack defines: the models under app/models whose class
  # is a Hyrax work.
  def work_types
    files('app/models/**/*.rb').filter_map do |path|
      klass = path.delete_prefix('app/models/').delete_suffix('.rb').camelize.safe_constantize
      klass if klass.is_a?(Class) && (klass < Hyrax::Work || (defined?(ActiveFedora::Base) && klass < ActiveFedora::Base && klass.include?(Hyrax::WorkBehavior)))
    end
  end

  # Feature names declared in config/features.rb, read by running the file
  # against a recorder instead of Flipflop.
  def feature_names
    path = root.join('config', 'features.rb')
    return [] unless path.exist?

    recorder = FeatureRecorder.new
    sandbox = Module.new
    sandbox.const_set(:Flipflop, Module.new { define_singleton_method(:configure) { |&block| recorder.instance_eval(&block) } })
    sandbox.module_eval(path.read, path.to_s)
    recorder.names
  end

  class FeatureRecorder
    attr_reader :names

    def initialize
      @names = []
    end

    def feature(name, **)
      @names << name.to_sym
    end

    # Groups and strategies take a block or options; only features matter here.
    def group(*, **)
      yield if block_given?
    end

    def strategy(*, **); end
  end

  # Writes a file into the knapsack for one example, then restores whatever was there.
  def with_file(relative_path, content)
    path = root.join(relative_path)
    original = path.binread if path.exist?
    created = path.dirname.ascend.take_while { |dir| !dir.exist? }
    FileUtils.mkdir_p(path.dirname)
    File.write(path, content)
    begin
      yield path
    ensure
      restore(path, original, created)
    end
  end

  def restore(path, original, created)
    return path.binwrite(original) if original

    FileUtils.rm_f(path)
    created.each { |dir| FileUtils.rmdir(dir) if dir.exist? && dir.empty? }
  end
end
