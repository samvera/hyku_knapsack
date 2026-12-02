# frozen_string_literal: true

require 'rails_helper'

# The pages a deploy must not break, rendered with the knapsack loaded. Run in
# both metadata modes (HYRAX_FLEXIBLE true and false, see build-test-lint.yaml),
# so a page that only breaks under one, such as Works > New for a flexible
# profile field (samvera/hyku#3371), fails here before it reaches staging.
#
# Hyku's own feature specs (hyrax-webapp/spec/features) test what each page
# does; this checks every page renders whole: a 200, no missing translations,
# and no literal `false` or `nil` leaking into the page chrome.
RSpec.describe 'smoke: pages', type: :feature, clean: true do
  let(:admin) { create(:admin) }
  let(:work_types) { Hyrax.config.curation_concerns }

  before do
    create(:registered_group)
    create(:admin_group)
    Hyrax::AdminSetCreateService.find_or_create_default_admin_set
  end

  def expect_whole_page(path)
    visit path

    expect(page.status_code).to eq(200), "#{path} returned #{page.status_code}"
    expect(page).not_to have_css('.translation_missing'), "#{path} has missing translations: #{page.all('.translation_missing').map { |node| node[:title] }.uniq.join(', ')}"
    chrome = page.all('header, nav, footer, .navbar, .sidebar').flat_map { |node| node.text.split(/\s+/) }
    expect(chrome & %w[false nil]).to be_empty, "#{path} shows a literal false or nil in its chrome"
  end

  def routes
    Rails.application.routes.url_helpers
  end

  # Work types register under their ActiveFedora name (GenericWork) while
  # Valkyrie saves the Resource counterpart (GenericWorkResource); both share
  # the routes of the registered name.
  def resource_class(klass)
    klass < Hyrax::Resource ? klass : "#{klass}Resource".constantize
  end

  # A public work, saved the way Hyrax's :hyrax_work factory does, which only
  # covers the work types it names.
  def persist(klass)
    unsaved = resource_class(klass).new(title: ["Smoke #{klass}"], creator: ['Smoke Creator'], depositor: admin.user_key)
    work = Hyrax.persister.save(resource: unsaved)
    Hyrax::VisibilityWriter.new(resource: work).assign_access_for(visibility: 'open')
    work.permission_manager.acl.save
    Hyrax.index_adapter.save(resource: work)
    work
  end

  it 'includes every work type the knapsack defines' do
    types = KnapsackOverrides.work_types
    skip 'this knapsack defines no work types yet' if types.empty?

    expect(work_types).to include(*types)
  end

  context 'as a visitor' do
    it 'renders the public pages' do
      %w[/ /catalog /catalog?q=smoke /catalog?f[generic_type_sim][]=Collection /contact /about /help /terms].each do |path|
        expect_whole_page(path)
      end
    end

    it "renders a public work's page for every work type" do
      work_types.each do |klass|
        work = persist(klass)
        expect_whole_page(routes.public_send("#{klass.model_name.singular_route_key}_path", work.id))
        expect(page).to have_content("Smoke #{klass}")
      end
    end
  end

  context 'as an admin' do
    before { login_as admin }

    it 'renders the dashboard and settings pages' do
      %w[
        /dashboard
        /dashboard/my/works
        /dashboard/my/collections
        /admin/users
        /admin/groups
        /admin/features
        /admin/appearance
        /admin/work_types/edit
        /admin/collection_types
        /admin/workflow_roles
        /admin/admin_sets
        /admin/metadata_profiles
        /pages/edit
        /content_blocks/edit
        /site/labels/edit
        /importers
        /exporters
      ].each { |path| expect_whole_page(path) }
    end

    # Works > New is the page samvera/hyku#3371 broke for one metadata profile.
    it 'renders Works > New for every work type' do
      work_types.each do |klass|
        expect_whole_page(routes.public_send("new_#{klass.model_name.singular_route_key}_path"))
        expect(page).to have_field("#{klass.model_name.param_key}[title][]")
      end
    end
  end
end
