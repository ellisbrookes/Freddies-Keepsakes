# frozen_string_literal: true

# The details a receipt or invoice needs beyond the line items: when the order
# was placed, how it was paid and where it's going. Shared by the order
# confirmation email and the PDF invoice so they always agree.
class OrderReceipt
  Payment = Data.define(:description, :amount)

  attr_reader :order

  def initialize(order)
    @order = order
  end

  def placed_on
    (order.completed_at || order.created_at).in_time_zone.to_date
  end

  def placed_on_text
    placed_on.strftime("%-d %B %Y")
  end

  # e.g. "Visa ending 4242", "Apple Pay (Visa ending 4242)", "Store credit"
  def payments
    order.payments.select { |payment| payment.completed? || payment.pending? }.map do |payment|
      Payment.new(description: describe(payment), amount: payment.display_amount.to_s)
    end
  end

  def refunded_total
    amount = order.payments.sum { |payment| payment.refunds.sum(&:amount) }
    Spree::Money.new(amount, currency: order.currency) if amount.positive?
  end

  def shipping_address_lines
    address_lines(order.ship_address)
  end

  def billing_address_lines
    address_lines(order.bill_address)
  end

  def billing_same_as_shipping?
    order.bill_address.present? && order.ship_address.present? &&
      address_lines(order.bill_address) == address_lines(order.ship_address)
  end

  private

  def describe(payment)
    source = payment.source

    case source
    when SolidusStripe::PaymentSource then describe_stripe(source)
    when Spree::StoreCredit then "Store credit"
    when Spree::CreditCard
      [ source.cc_type.to_s.titleize.presence || "Card", ("ending #{source.last_digits}" if source.last_digits.present?) ].compact.join(" ")
    else
      payment.payment_method&.name.presence || "Payment"
    end
  end

  # Stripe only keeps a reference to the card, so this asks Stripe for the
  # brand and last four digits. If Stripe can't be reached, say "Card" rather
  # than failing the email or invoice.
  def describe_stripe(source)
    stripe_method = source.stripe_payment_method
    return "Card" if stripe_method.nil?

    if stripe_method.type == "card"
      card = stripe_method.card
      description = "#{card_brand(card.brand)} ending #{card.last4}"
      wallet = card.respond_to?(:wallet) && card.wallet&.type
      wallet ? "#{wallet.to_s.titleize} (#{description})" : description
    else
      stripe_method.type.to_s.titleize
    end
  rescue Stripe::StripeError, Net::OpenTimeout, SocketError => e
    Rails.logger.warn("[OrderReceipt] Couldn't fetch Stripe card details for #{order.number}: #{e.class}")
    "Card"
  end

  CARD_BRANDS = { "amex" => "American Express", "mastercard" => "Mastercard", "visa" => "Visa",
                  "discover" => "Discover", "diners" => "Diners Club", "jcb" => "JCB",
                  "unionpay" => "UnionPay" }.freeze

  def card_brand(brand)
    CARD_BRANDS.fetch(brand.to_s, brand.to_s.titleize.presence || "Card")
  end

  def address_lines(address)
    return [] if address.blank?

    [
      address.name,
      address.company,
      address.address1,
      address.address2,
      address.city,
      address.state&.name.presence || address.state_name,
      address.zipcode,
      address.country&.name
    ].map { |line| line.to_s.strip }.reject(&:blank?)
  end
end
