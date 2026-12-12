# frozen_string_literal: true

# Rebuilds the site's tab and home-screen icons from the elephant in the logo:
# public/favicon.ico, public/favicon.png and public/apple-touch-icon.png.
#
#   bundle exec ruby script/make_icons.rb
#
# The logo's line drawing is too thin to read at tab size, so the lines are
# thickened, more for smaller icons, and drawn in the site's teal. Tab icons
# have a see-through background. The home-screen icon sits on cream, because
# iPhones put black behind a see-through one.
require "vips"

ROOT = File.expand_path("..", __dir__)
LOGO = File.join(ROOT, "app/assets/images/logo_keepsakes.svg")
TEAL = [ 23, 116, 138 ].freeze
CREAM = [ 251, 248, 242 ].freeze
CANVAS = 520

# Line thickness in canvas pixels for each output size.
def weight(size)
  { 16 => 22, 32 => 15, 48 => 11 }.fetch(size, 9)
end

def disk(radius)
  n = 2 * radius + 1
  Vips::Image.new_from_array(Array.new(n) { |y| Array.new(n) { |x| (x - radius)**2 + (y - radius)**2 <= radius**2 ? 255 : 128 } })
end

# The elephant is a PNG embedded in the logo SVG.
def elephant
  @elephant ||= Vips::Image.new_from_buffer(File.read(LOGO)[/href="data:image\/png;base64,([^"]+)"/, 1].unpack1("m"), "")
end

def solid(rgb)
  Vips::Image.black(CANVAS, CANVAS).new_from_image(rgb).cast(:uchar).copy(interpretation: :srgb)
end

def icon(size, background: nil)
  mask = (elephant[3] > 60).ifthenelse(255, 0).cast(:uchar)
  left, top, width, height = mask.find_trim(threshold: 10, background: [ 0 ])
  mask = mask.crop(left, top, width, height)
  fill = background ? 0.78 : 0.96
  mask = mask.resize(CANVAS * fill / [ width, height ].max, kernel: :nearest)
  mask = mask.morph(disk(weight(size) / 2), :dilate).gaussblur(1.2)
  mask = mask.embed((CANVAS - mask.width) / 2, (CANVAS - mask.height) / 2, CANVAS, CANVAS).cast(:uchar)

  drawing = solid(TEAL).bandjoin(mask)
  image = background ? solid(background).bandjoin(255).composite2(drawing, :over).flatten : drawing
  image.cast(:uchar).copy(interpretation: :srgb).thumbnail_image(size, height: size)
end

def png(image) = image.write_to_buffer(".png", compression: 9, strip: true)

# An .ico holding PNG images, which every current browser reads.
def write_ico(path, sizes)
  images = sizes.map { |size| png(icon(size)) }
  offset = 6 + 16 * sizes.size
  entries = sizes.zip(images).map do |size, data|
    entry = [ size % 256, size % 256, 0, 0, 1, 32, data.bytesize, offset ].pack("C4v2V2")
    offset += data.bytesize
    entry
  end
  File.binwrite(path, [ 0, 1, sizes.size ].pack("v3") + entries.join + images.join)
end

write_ico(File.join(ROOT, "public/favicon.ico"), [ 16, 32, 48, 64 ])
File.binwrite(File.join(ROOT, "public/favicon.png"), png(icon(64)))
File.binwrite(File.join(ROOT, "public/apple-touch-icon.png"), png(icon(180, background: CREAM)))
puts "Wrote public/favicon.ico, public/favicon.png and public/apple-touch-icon.png"
