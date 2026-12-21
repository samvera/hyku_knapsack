# frozen_string_literal: true

# OVERRIDE ActiveStorage 7.2.3.2 Vips.block_untrusted: re-enables libvips' PDF and JPEG 2000 loaders after Active Storage blocks them at boot.
#   Remove once samvera/hyku#3670 is released.
require 'ruby-vips'

Vips.block_untrusted(true)
Vips.block('VipsForeignLoadPdf', false)
Vips.block('VipsForeignLoadJp2k', false)
