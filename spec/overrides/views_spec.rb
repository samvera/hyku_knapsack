# frozen_string_literal: true

require 'rails_helper'

# The engine puts the knapsack's app/views ahead of the host's on every
# controller (lib/hyku_knapsack/engine.rb), so a knapsack template replaces the
# host's template of the same name. A controller that copied its view paths
# before that ran, or a Hyku change to the order, silently brings the host's
# template back while every page still returns 200.
RSpec.describe 'knapsack view overrides' do
  let(:knapsack_views) { KnapsackOverrides.root.join('app', 'views').to_s }

  # Splits app/views/hyrax/base/_form.html.erb into the lookup Rails would do
  # for it: name "form", prefix "hyrax/base", partial, html format.
  def lookup_for(relative_path)
    path = relative_path.delete_prefix('app/views/')
    dir = File.dirname(path)
    name, *extensions = File.basename(path).split('.')
    format = extensions[-2] if extensions.size >= 2
    { name: name.delete_prefix('_'), prefix: dir == '.' ? '' : dir, partial: name.start_with?('_'), format: }
  end

  def resolve(controller, relative_path)
    lookup = lookup_for(relative_path)
    context = controller.new.lookup_context
    context.formats = [lookup[:format].to_sym] if lookup[:format]
    context.find_all(lookup[:name], [lookup[:prefix]], lookup[:partial]).first&.identifier
  end

  # Every controller a route points at, loaded. (Rails.application.eager_load!
  # would do, but Hyku has controllers that do not load in the test environment.)
  def routed_controllers
    Rails.application.routes.routes.filter_map { |route| route.defaults[:controller] }.uniq.filter_map do |name|
      "#{name}_controller".camelize.safe_constantize
    rescue NameError, LoadError
      nil
    end
  end

  it 'come first in the view paths of every controller' do
    routed_controllers

    behind = ([::ApplicationController] + ::ApplicationController.descendants).reject do |controller|
      controller.view_paths.map(&:to_s).first == knapsack_views
    end

    expect(behind.map(&:name)).to be_empty, "controllers that look up the host's views first: #{behind.map(&:name).join(', ')}"
  end

  it 'resolve to the knapsack template' do
    views = KnapsackOverrides.views
    skip 'this knapsack overrides no views yet' if views.empty?

    lost = views.filter_map do |view|
      found = resolve(::ApplicationController, view)
      "#{view}: resolved to #{found.inspect}" unless found == KnapsackOverrides.root.join(view).to_s
    end

    expect(lost).to be_empty, "#{lost.size} of #{views.size} knapsack views lost to another template:\n#{lost.join("\n")}"
  end

  # The checks above read the configuration; this one renders a page. It
  # overrides Hyku's footer, which every layout renders, for one example.
  describe 'on a rendered page', type: :feature do
    let(:marker) { 'Knapsack footer override' }

    around do |example|
      KnapsackOverrides.with_file('app/views/shared/_footer.html.erb', "<footer>#{marker}</footer>\n") do
        ActionView::LookupContext::DetailsKey.clear
        example.run
      end
      ActionView::LookupContext::DetailsKey.clear
    end

    it "replace the host's template" do
      visit '/'

      expect(page).to have_css('footer', text: marker)
    end
  end
end
