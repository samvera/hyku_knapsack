# frozen_string_literal: true

require 'rails_helper'

RSpec.describe HykuKnapsack do
  describe '.work_types' do
    let(:list) { Tempfile.new(['work_types', '.yml']) }

    after { list.close! }

    def listing(content)
      list.write(content)
      list.flush
      described_class.work_types(list.path)
    end

    it 'gives each listed type as a symbol' do
      expect(listing("# Work types\n- thing\n- abc/thing\n")).to eq [:thing, :"abc/thing"]
    end

    it 'gives none for a list of only comments' do
      expect(listing("# Work types\n")).to eq []
    end

    it 'gives none without a list' do
      expect(described_class.work_types(File.join(Dir.tmpdir, 'no_such_work_types.yml'))).to eq []
    end
  end
end
