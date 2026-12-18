# frozen_string_literal: true

require 'rails_helper'
require 'tmpdir'

# rubocop:disable RSpec/DescribeClass
RSpec.describe 'bin/db-migrate-seed.sh' do
  let(:env) do
    { 'HYRAX_SKIP_WINGS' => nil, 'DB_HOST' => 'db', 'DB_PORT' => '5432',
      'SOLR_HOST' => 'solr', 'SOLR_PORT' => '8983',
      'FCREPO_HOST' => 'fcrepo', 'FCREPO_PORT' => '8080' }
  end
  let(:pending_check) { 'db:abort_if_pending_migrations' }

  # The bundle stub records each `bundle exec rails <task>` and fails the tasks listed in FAILING_TASKS.
  def stub_bin(dir)
    FileUtils.cp(HykuKnapsack::Engine.root.join('bin', 'db-migrate-seed.sh'), dir)
    File.write(File.join(dir, 'service-wait.sh'), "#!/bin/sh\necho \"$1\" >> waits\n")
    File.write(File.join(dir, 'bundle'), <<~SH)
      #!/bin/sh
      echo "$3" >> tasks
      case " $FAILING_TASKS " in *" $3 "*) exit 1 ;; esac
    SH
    FileUtils.chmod(0o755, Dir.glob(File.join(dir, '*')))
  end

  def run_script(overrides = {})
    Dir.mktmpdir do |dir|
      stub_bin(dir)
      path = { 'PATH' => "#{dir}:#{ENV['PATH']}" }
      success = system(env.merge(path, overrides), File.join(dir, 'db-migrate-seed.sh'), chdir: dir, out: File::NULL)
      waits, tasks = %w[waits tasks].map do |name|
        file = File.join(dir, name)
        File.exist?(file) ? File.readlines(file, chomp: true) : []
      end
      { success:, waits:, tasks: }
    end
  end

  def service_waits(overrides = {})
    result = run_script(overrides)
    expect(result[:success]).to be true
    result[:waits]
  end

  it 'waits for Fedora when Wings is enabled' do
    expect(service_waits).to eq ['db:5432', 'fcrepo:8080', 'solr:8983']
  end

  it 'skips Fedora when HYRAX_SKIP_WINGS is set' do
    expect(service_waits('HYRAX_SKIP_WINGS' => 'true')).to eq ['db:5432', 'solr:8983']
  end

  it 'casts HYRAX_SKIP_WINGS the way Hyrax.config.disable_wings does' do
    expect(service_waits('HYRAX_SKIP_WINGS' => '1')).to eq ['db:5432', 'solr:8983']
  end

  it 'skips Fedora when FCREPO_HOST is the no-Fedora sentinel' do
    expect(service_waits('FCREPO_HOST' => 'NO_FCREPO_HOST_DEFINED')).to eq ['db:5432', 'solr:8983']
  end

  it 'skips Fedora when FCREPO_HOST is unset' do
    expect(service_waits('FCREPO_HOST' => nil)).to eq ['db:5432', 'solr:8983']
  end

  it 'does not migrate or seed when nothing is pending' do
    expect(run_script).to include(success: true, tasks: [pending_check])
  end

  it 'migrates and seeds when migrations are pending' do
    expect(run_script('FAILING_TASKS' => pending_check))
      .to include(success: true, tasks: [pending_check, 'db:create', 'db:migrate', 'db:seed'])
  end

  it 'fails without seeding when a migration fails' do
    expect(run_script('FAILING_TASKS' => "#{pending_check} db:migrate"))
      .to include(success: false, tasks: [pending_check, 'db:create', 'db:migrate'])
  end
end
# rubocop:enable RSpec/DescribeClass
