# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'config/initializers/3vips_loaders.rb' do
  it 'lets libvips load PDFs' do
    pdf = HykuKnapsack::Engine.root.join('spec', 'fixtures', 'pdfs', 'portrait.pdf').to_s

    expect(Vips::Image.pdfload(pdf).width).to eq 612
  end

  it 'lets libvips load JPEG 2000' do
    jp2 = HykuKnapsack::Engine.root.join('spec', 'fixtures', 'images', 'page.jp2').to_s

    expect(Vips::Image.jp2kload(jp2).width).to eq 40
  end

  it 'leaves the other untrusted loaders blocked' do
    %i[matload svgload].each do |loader|
      expect { Vips::Image.public_send(loader, '/nonexistent') }
        .to raise_error(Vips::Error, /#{loader}: operation is blocked/)
    end
  end
end
