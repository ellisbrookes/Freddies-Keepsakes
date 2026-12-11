# frozen_string_literal: true

require "solidus_stripe_spec_helper"

RSpec.describe OrderReceipt do
  let(:order) { create(:completed_order_with_totals) }
  let(:receipt) { described_class.new(order) }

  it "gives the date the order was placed" do
    order.update_columns(completed_at: Time.zone.local(2026, 12, 3, 14, 0))

    expect(receipt.placed_on_text).to eq("3 December 2026")
  end

  describe "#payments" do
    it "describes a saved card by its type and last digits" do
      card = create(:credit_card, cc_type: "visa", last_digits: "1111")
      create(:payment, order: order, source: card, amount: order.total, state: "completed")

      expect(receipt.payments.map(&:description)).to eq([ "Visa ending 1111" ])
      expect(receipt.payments.first.amount).to eq(order.display_total.to_s)
    end

    it "leaves out failed and void payments" do
      create(:payment, order: order, state: "failed")
      create(:payment, order: order, state: "void")

      expect(receipt.payments).to be_empty
    end

    context "with a Stripe payment" do
      let(:stripe_method) { create(:solidus_stripe_payment_method) }
      let(:source) { SolidusStripe::PaymentSource.create!(payment_method: stripe_method, stripe_payment_method_id: "pm_123") }

      before { create(:payment, order: order, payment_method: stripe_method, source: source, amount: order.total, state: "completed") }

      def stub_stripe_card(brand:, last4:, wallet: nil)
        card = Stripe::StripeObject.construct_from(brand: brand, last4: last4, wallet: wallet && { type: wallet })
        stripe_payment_method = Stripe::StripeObject.construct_from(type: "card")
        allow(stripe_payment_method).to receive(:card).and_return(card)
        allow_any_instance_of(SolidusStripe::PaymentSource).to receive(:stripe_payment_method).and_return(stripe_payment_method)
      end

      it "asks Stripe for the card brand and last four digits" do
        stub_stripe_card(brand: "mastercard", last4: "4444")

        expect(receipt.payments.map(&:description)).to eq([ "Mastercard ending 4444" ])
      end

      it "names the wallet for Apple Pay and Google Pay" do
        stub_stripe_card(brand: "visa", last4: "4242", wallet: "apple_pay")

        expect(receipt.payments.map(&:description)).to eq([ "Apple Pay (Visa ending 4242)" ])
      end

      it "says Card if Stripe can't be reached" do
        allow_any_instance_of(SolidusStripe::PaymentSource).to receive(:stripe_payment_method)
          .and_raise(Stripe::APIConnectionError, "down")

        expect(receipt.payments.map(&:description)).to eq([ "Card" ])
      end
    end
  end

  it "totals refunds" do
    payment = create(:payment, order: order, amount: order.total, state: "completed")
    create(:refund, payment: payment, amount: 5)

    expect(receipt.refunded_total.to_s).to eq(Spree::Money.new(5, currency: order.currency).to_s)
  end

  it "has no refunded total when nothing was refunded" do
    expect(receipt.refunded_total).to be_nil
  end

  it "lists the delivery address, and knows when billing matches it" do
    order.bill_address = order.ship_address.dup
    order.save!

    expect(receipt.shipping_address_lines).to include(order.ship_address.address1, order.ship_address.zipcode)
    expect(receipt).to be_billing_same_as_shipping
  end
end
