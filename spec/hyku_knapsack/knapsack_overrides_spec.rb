# frozen_string_literal: true

require 'rails_helper'

RSpec.describe KnapsackOverrides do
  describe '.with_file' do
    let(:dir) { described_class.root.join('tmp', 'with_file_spec') }

    after { FileUtils.rm_rf(dir) }

    it "puts back the knapsack's own file" do
      FileUtils.mkdir_p(dir)
      dir.join('file.txt').write('knapsack')

      described_class.with_file('tmp/with_file_spec/file.txt', 'spec') do |path|
        expect(path.read).to eq 'spec'
      end

      expect(dir.join('file.txt').read).to eq 'knapsack'
    end

    it 'removes a new file and the directories it created' do
      described_class.with_file('tmp/with_file_spec/new/file.txt', 'spec') { nil }

      expect(dir).not_to exist
    end
  end
end
