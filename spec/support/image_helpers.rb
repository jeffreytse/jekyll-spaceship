# frozen_string_literal: true

require 'zlib'

# Tiny but valid image files, written byte by byte, for specs that read
# image sizes.
module ImageHelpers
  def png_bytes(width, height)
    chunk = lambda do |type, data|
      [data.bytesize].pack('N') + type + data + [Zlib.crc32(type + data)].pack('N')
    end
    # 8-bit greyscale, one filter byte and `width` zero bytes per row
    ihdr = [width, height, 8, 0, 0, 0, 0].pack('NNCCCCC')
    idat = Zlib::Deflate.deflate("\0" * ((width + 1) * height))
    "\x89PNG\r\n\x1A\n".b + chunk.call('IHDR', ihdr) + chunk.call('IDAT', idat) + chunk.call('IEND', '')
  end

  def gif_bytes(width, height)
    # header, logical screen without color table, one image with a
    # 2-color table and a 1-pixel LZW stream, trailer
    'GIF89a'.b + [width, height].pack('vv') + "\x80\x00\x00".b +
      "\x00\x00\x00\xFF\xFF\xFF".b +
      ",".b + [0, 0, 1, 1].pack('vvvv') + "\x00".b +
      "\x02\x02\x44\x01\x00".b + ';'.b
  end

  # A JPEG header: an APP0 (JFIF) segment, fill bytes, a DHT segment (not a
  # frame) and the frame header `sof` (0xC0 baseline, 0xC2 progressive).
  def jpeg_bytes(width, height, sof: 0xC0)
    app0 = "\xFF\xE0".b + [16].pack('n') + "JFIF\x00\x01\x01\x00\x00\x01\x00\x01\x00\x00".b
    # one Huffman table with a single 1-bit code
    table = "\x00".b + ([1] + [0] * 15).pack('C*') + "\x00".b
    dht = "\xFF\xC4".b + [table.bytesize + 2].pack('n') + table
    frame = "\xFF".b + [sof].pack('C') + [11].pack('n') + [8, height, width, 1].pack('CnnC') + "\x01\x11\x00".b
    "\xFF\xD8".b + app0 + "\xFF\xFF".b + dht + frame + "\xFF\xD9".b
  end

  def webp_bytes(width, height, format: :vp8)
    chunk = case format
            when :vp8
              data = "\x00\x00\x00\x9D\x01\x2A".b + [width, height].pack('vv')
              'VP8 '.b + [data.bytesize].pack('V') + data
            when :vp8l
              data = "\x2F".b + [(width - 1) | ((height - 1) << 14)].pack('V')
              'VP8L'.b + [data.bytesize].pack('V') + data + "\x00".b
            when :vp8x
              data = "\x00\x00\x00\x00".b + [width - 1].pack('V')[0, 3] + [height - 1].pack('V')[0, 3]
              'VP8X'.b + [data.bytesize].pack('V') + data
            end
    'RIFF'.b + [chunk.bytesize + 4].pack('V') + 'WEBP'.b + chunk
  end

  def svg_bytes(attributes)
    %(<?xml version="1.0"?>\n<!-- an icon -->\n<svg xmlns="http://www.w3.org/2000/svg" #{attributes}><rect/></svg>\n)
  end
end

RSpec.configure do |config|
  config.include ImageHelpers
end
