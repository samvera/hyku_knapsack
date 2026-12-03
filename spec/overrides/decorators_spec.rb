# frozen_string_literal: true

require 'rails_helper'

# The engine loads every app/**/*_decorator*.rb and lib/**/*_decorator*.rb in
# to_prepare (lib/hyku_knapsack/engine.rb). A decorator that stops loading, or
# whose prepend no longer reaches its target, leaves Hyku's behavior in place.
RSpec.describe 'knapsack decorators' do
  # "Target.prepend(Mod)", "Target.singleton_class.prepend(Mod)" and the
  # send(:prepend, Mod) forms, as [target, module, singleton?]. A bare
  # `prepend` inside class_eval, or an `include`, is not checked.
  def prepends(file)
    pattern = /^\s*([A-Z][\w:]*)(\.singleton_class)?\.(?:prepend\(|send\(:prepend,\s*)([A-Z][\w:]*)\)/
    KnapsackOverrides.root.join(file).read.scan(pattern).map do |target, singleton, mod|
      [target, mod, singleton.present?]
    end
  end

  it 'are loaded' do
    decorators = KnapsackOverrides.decorators
    skip 'this knapsack has no decorators yet' if decorators.empty?
    # Without cached classes the engine uses `load`, which $LOADED_FEATURES does not record.
    skip 'decorators are loaded with `load` when classes are not cached' unless Rails.configuration.cache_classes

    loaded = $LOADED_FEATURES.to_set
    expect(decorators.reject { |file| loaded.include?(KnapsackOverrides.root.join(file).to_s) }).to be_empty
  end

  it 'reach the classes they prepend to' do
    decorators = KnapsackOverrides.decorators
    skip 'this knapsack has no decorators yet' if decorators.empty?

    lost = decorators.flat_map do |file|
      prepends(file).filter_map do |target, mod, singleton|
        klass = target.safe_constantize
        decorator = mod.safe_constantize
        next "#{file}: #{target} is not defined" unless klass
        next "#{file}: #{mod} is not defined" unless decorator

        ancestors = singleton ? klass.singleton_class.ancestors : klass.ancestors
        "#{file}: #{mod} is not in #{target}'s ancestors" unless ancestors.include?(decorator)
      end
    end

    expect(lost).to be_empty, lost.join("\n")
  end
end
