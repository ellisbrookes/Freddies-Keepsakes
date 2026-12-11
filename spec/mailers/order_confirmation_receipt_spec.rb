# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

RSpec.describe "Order confirmation receipt", type: :mailer do
  let(:store) { create(:store) }
  let(:order) { create(:completed_order_with_totals, store: store) }
  let(:mail) { Spree::OrderMailer.confirm_email(order) }

  def html(mail) = mail.html_part.body.decoded
  def text(mail) = mail.text_part.body.decoded

  before do
    card = create(:credit_card, cc_type: "visa", last_digits: "1111")
    create(:payment, order: order, source: card, amount: order.total, state: "completed")
    order.update_columns(completed_at: Time.zone.local(2026, 12, 3, 14, 0))
  end

  it "shows when it was placed, how it was paid and where it's going" do
    [ html(mail), text(mail) ].each do |body|
      expect(body).to include("Placed on 3 December 2026", "Paid with Visa ending 1111")
      expect(body).to include("Delivering to", order.ship_address.address1)
    end
  end

  it "attaches the PDF invoice" do
    attachment = mail.attachments["invoice-#{order.number}.pdf"]

    expect(attachment).to be_present
    expect(attachment.mime_type).to eq("application/pdf")
    expect(attachment.body.decoded).to start_with("%PDF")
  end

  it "still sends the confirmation if the invoice can't be made" do
    allow_any_instance_of(OrderInvoicePdf).to receive(:render).and_raise("boom")

    expect(mail.attachments).to be_empty
    expect(html(mail)).to include(order.number)
  end
end
