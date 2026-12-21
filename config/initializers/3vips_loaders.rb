# frozen_string_literal: true

require 'ruby-vips'

# Active Storage blocks libvips' untrusted loaders; thumbnails and riiif need PDF and JPEG 2000.
Vips.block_untrusted(true)
Vips.block('VipsForeignLoadPdf', false)
Vips.block('VipsForeignLoadJp2k', false)
