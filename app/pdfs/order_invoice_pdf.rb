# frozen_string_literal: true

require "prawn"
require "prawn/table"

# Text is converted to Windows-1252 before drawing (see #plain), so the
# built-in fonts' "limited UTF-8 support" warning is noise.
Prawn::Fonts::AFM.hide_m17n_warning = true

# A one-page (or more, for big orders) PDF invoice for a completed order:
# attached to the order confirmation email and downloadable from the order page.
#
# Uses Prawn's built-in Helvetica, which covers Western European text (£,
# accents, curly quotes). Anything it can't draw, such as emoji in a
# personalisation, is left out of the PDF only; the email still shows it.
class OrderInvoicePdf
  INK = "28313B"
  SLATE = "465361"
  MUTED = "616161"
  TEAL = "17748A"
  RULE = "D9D2C5"
  LINEN = "F4EEE4"

  def initialize(order)
    @order = order
    @store = order.store
    @receipt = OrderReceipt.new(order)
  end

  def filename
    "invoice-#{@order.number}.pdf"
  end

  def render
    pdf = Prawn::Document.new(page_size: "A4", margin: [ 48, 48, 60, 48 ],
                              info: { Title: "Invoice #{@order.number}", Author: plain(@store.name),
                                      Creator: plain(@store.name) })
    pdf.font "Helvetica", size: 10
    pdf.default_leading 2

    header(pdf)
    addresses(pdf)
    items(pdf)
    totals(pdf)
    footer(pdf)
    page_numbers(pdf)

    pdf.render
  end

  private

  def header(pdf)
    top = pdf.cursor
    pdf.image logo_path, width: 170, at: [ 0, top ]

    pdf.bounding_box([ pdf.bounds.right - 220, top ], width: 220) do
      # Times stands in for the site's Source Serif headings.
      pdf.font("Times-Roman") { pdf.text "Invoice", size: 30, color: INK, align: :right }
      pdf.move_down 6
      label_value(pdf, "Invoice number", @order.number)
      label_value(pdf, "Date", @receipt.placed_on_text)
      label_value(pdf, "Status", paid_status)
    end

    pdf.move_cursor_to(top - 110) if pdf.cursor > top - 110
    pdf.stroke_color RULE
    pdf.stroke_horizontal_rule
    pdf.move_down 18
  end

  def addresses(pdf)
    columns = [ [ "From", seller_lines ] ]
    columns << [ "Deliver to", @receipt.shipping_address_lines ] if @receipt.shipping_address_lines.any?
    if @receipt.billing_address_lines.any?
      bill_to = @receipt.billing_same_as_shipping? ? [ "Same as delivery address" ] : @receipt.billing_address_lines
      columns << [ "Bill to", bill_to + [ @order.email ].compact ]
    end

    width = pdf.bounds.width / 3
    top = pdf.cursor
    heights = columns.each_with_index.map do |(title, lines), index|
      pdf.bounding_box([ index * width, top ], width: width - 12) do
        pdf.text title.upcase, size: 8, style: :bold, color: TEAL, character_spacing: 1
        pdf.move_down 4
        lines.each { |line| pdf.text plain(line), color: INK }
      end
      top - pdf.cursor
    end
    pdf.move_cursor_to(top - heights.max)
    pdf.move_down 22
  end

  def items(pdf)
    rows = [ [ "Item", "Qty", "Price", "Total" ] ]
    @order.line_items.each do |item|
      description = [ "<b>#{escape(item.variant.product.name)}</b>" ]
      description << "<color rgb='#{MUTED}'>#{escape(item.variant.options_text)}</color>" if item.variant.options_text.present?
      if item.personalisation.present?
        description << "<color rgb='#{TEAL}'>Personalisation: “#{escape(item.personalisation)}”</color>"
      end
      rows << [ description.join("\n"), item.quantity.to_s, item.single_money.to_s, item.display_amount.to_s ]
    end

    pdf.table(rows, header: true, width: pdf.bounds.width,
                    column_widths: { 1 => 40, 2 => 75, 3 => 80 },
                    cell_style: { inline_format: true, borders: [ :bottom ], border_color: RULE,
                                  padding: [ 8, 6, 8, 6 ], text_color: INK, size: 10 }) do |table|
      table.row(0).font_style = :bold
      table.row(0).size = 8
      table.row(0).text_color = SLATE
      table.row(0).background_color = LINEN
      table.row(0).borders = []
      table.columns(1..3).align = :right
    end
    pdf.move_down 12
  end

  def totals(pdf)
    rows = [ [ "Subtotal", @order.display_item_total.to_s ] ]
    @order.all_adjustments.promotion.eligible.group_by(&:label).each do |label, adjustments|
      rows << [ plain(label), money(adjustments.sum(&:amount)) ]
    end
    @order.shipments.group_by { |shipment| shipment.selected_shipping_rate&.name }.each do |name, shipments|
      rows << [ plain([ "Delivery", name ].compact.join(": ")), money(shipments.sum(&:total_before_tax)) ]
    end
    @order.all_adjustments.tax.eligible.group_by(&:label).each do |label, adjustments|
      rows << [ plain(label), money(adjustments.sum(&:amount)) ]
    end
    total_row = rows.length
    rows << [ "Total", @order.display_total.to_s ]
    @receipt.payments.each { |payment| rows << [ plain("Paid with #{payment.description}"), payment.amount ] }
    rows << [ "Refunded", "-#{@receipt.refunded_total}" ] if @receipt.refunded_total

    width = 310
    pdf.indent(pdf.bounds.width - width) do
      pdf.table(rows, width: width, column_widths: { 1 => 90 },
                      cell_style: { borders: [], padding: [ 3, 6, 3, 6 ], text_color: INK, size: 10 }) do |table|
        table.columns(1).align = :right
        table.row(total_row).font_style = :bold
        table.row(total_row).size = 12
        table.row(total_row).borders = [ :top ]
        table.row(total_row).border_color = RULE
        table.row(total_row).padding = [ 7, 6, 7, 6 ]
        table.rows((total_row + 1)..(rows.length - 1)).text_color = MUTED if rows.length > total_row + 1
      end
    end
  end

  def footer(pdf)
    pdf.move_down 36
    pdf.font("Times-Roman") { pdf.text "Thank you for supporting my little business!", size: 14, color: INK }
    pdf.move_down 2
    pdf.text plain("Questions about your order? Email #{@store.mail_from_address.presence || 'us'} " \
                   "and quote #{@order.number}."), color: MUTED
  end

  def page_numbers(pdf)
    pdf.number_pages plain("#{@store.name}  |  Invoice #{@order.number}  |  Page <page> of <total>"),
                     at: [ 0, -24 ], width: pdf.bounds.width, align: :center, size: 8, color: MUTED
  end

  def label_value(pdf, label, value)
    pdf.text "<color rgb='#{MUTED}'>#{escape(label)}:</color> <b>#{escape(value)}</b>",
             inline_format: true, align: :right, color: INK
  end

  # Based on what was taken, so a later partial refund (listed under the
  # totals) doesn't turn a paid order into "part paid".
  def paid_status
    taken = @order.payments.select(&:completed?).sum(&:amount)
    if taken >= @order.total then "Paid"
    elsif taken.positive? then "Part paid"
    else "Awaiting payment"
    end
  end

  # The store's address only appears if it's filled in under Admin > Settings >
  # Stores, so a home address is never printed by default.
  def seller_lines
    address = @store.address
    address_lines = address ? [ address.address1, address.address2, address.city, address.zipcode ] : []
    [ @store.name, *address_lines, @store.mail_from_address, site_host ].map { |line| line.to_s.strip }.reject(&:blank?)
  end

  def site_host
    url = @store.url.to_s
    url = "https://#{url}" unless url.match?(%r{\Ahttps?://})
    URI(url).host
  rescue URI::InvalidURIError
    nil
  end

  def money(amount)
    Spree::Money.new(amount, currency: @order.currency).to_s
  end

  def logo_path
    Rails.root.join("app/assets/images/logo_keepsakes_horizontal.png").to_s
  end

  # Prawn's built-in fonts use Windows-1252, so drop characters outside it.
  def plain(text)
    text.to_s.encode("Windows-1252", invalid: :replace, undef: :replace, replace: "")
        .encode("UTF-8").squeeze(" ").strip
  end

  # For text inside Prawn's inline formatting (<b>, <color>).
  def escape(text)
    plain(text).gsub("&", "&amp;").gsub("<", "&lt;").gsub(">", "&gt;")
  end
end
