# frozen_string_literal: true

# Inline styles for the shop's emails, matching the site's linen theme
# (config/tailwind.config.js). Email apps ignore most <style> blocks, so every
# template uses these on its elements directly.
module EmailStyles
  LINEN = "#F4EEE4"      # page background (sand)
  CREAM = "#FBF8F2"      # soft panels
  CARD_BORDER = "#E7DFD1"
  INK = "#28313B"
  MUTED = "#566475"
  TEAL = "#17748A"
  SERIF = "Georgia,'Times New Roman',serif"
  SANS = "Helvetica,Arial,sans-serif"

  TEXT = "font-family:#{SANS};font-size:15px;line-height:23px;color:#{INK};".freeze
  SMALL = "font-family:#{SANS};font-size:13px;line-height:20px;color:#{MUTED};".freeze
  GREETING = "font-family:#{SERIF};font-size:22px;line-height:28px;color:#{INK};font-weight:normal;margin:0 0 12px;".freeze
  HEADING = "font-family:#{SERIF};font-size:19px;line-height:25px;color:#{INK};font-weight:normal;margin:0 0 4px;".freeze
  LABEL = "font-family:#{SANS};font-size:11px;line-height:16px;color:#{TEAL};font-weight:bold;letter-spacing:1.5px;text-transform:uppercase;margin:0 0 6px;".freeze
  LINK = "color:#{TEAL};text-decoration:underline;".freeze
  RULE = "border-top:1px solid #{CARD_BORDER};".freeze
  PANEL = "background-color:#{CREAM};border:1px solid #{CARD_BORDER};border-radius:12px;border-collapse:separate;".freeze
  BUTTON = "display:inline-block;background-color:#{TEAL};color:#FFFFFF;font-family:#{SANS};font-size:13px;" \
           "font-weight:bold;letter-spacing:1px;text-transform:uppercase;text-decoration:none;" \
           "padding:13px 26px;border-radius:999px;".freeze
end
