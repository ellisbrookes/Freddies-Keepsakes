# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"
require "pdf-reader"

RSpec.describe OrderInvoicePdf do
  let(:order) { create(:completed_order_with_totals) }

  def pdf_text(order)
    reader = PDF::Reader.new(StringIO.new(described_class.new(order).render))
    reader.pages.map(&:text).join("\n").squeeze(" ")
  end

  it "is a PDF named after the order" do
    pdf = described_class.new(order)

    expect(pdf.render).to start_with("%PDF")
    expect(pdf.filename).to eq("invoice-#{order.number}.pdf")
  end

  it "shows the invoice number, items, delivery address and total" do
    text = pdf_text(order)

    expect(text).to include("Invoice", order.number, order.line_items.first.variant.product.name)
    expect(text).to include(order.ship_address.address1, order.ship_address.zipcode)
    expect(text).to include("Total", order.display_total.to_s)
  end

  it "shows how it was paid, and calls a later partial refund a refund, not part payment" do
    card = create(:credit_card, cc_type: "visa", last_digits: "1111")
    payment = create(:payment, order: order, source: card, amount: order.total, state: "completed")
    create(:refund, payment: payment, amount: 5)

    text = pdf_text(order)

    expect(text).to include("Paid with Visa ending 1111", "Status: Paid", "Refunded")
    expect(text).not_to include("Part paid")
  end

  it "shows personalisation, and copes with characters the PDF font can't draw" do
    order.line_items.first.update!(personalisation: "Freddie’s dino 🦖 Zoë")

    text = pdf_text(order)

    expect(text).to include("Personalisation:", "Freddie’s dino", "Zoë")
    expect(text).not_to include("🦖")
  end
end
