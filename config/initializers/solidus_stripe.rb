# frozen_string_literal: true

SolidusStripe.configure do |config|
  # List of webhook events you want to handle.
  # For instance, if you want to handle the `payment_intent.succeeded` event,
  # you should add it to the list below. A corresponding
  # `:"stripe.payment_intent.succeeded"` event will be published in `Spree::Bus`
  # whenever a `payment_intent.succeeded` event is received from Stripe.
  # config.webhook_events = %i[payment_intent.succeeded]
  #
  # Number of seconds while a webhook event is valid after its creation.
  # Defaults to the same value as Stripe's default.
  # config.webhook_signature_tolerance = 150
  #
  # Name of the `Spree::RefundReason` used for Stripe-generated refunds.
  # Defaults to {SolidusStripe::DEFAULT_STRIPE_REFUND_REASON_NAME}. If you
  # change it, make sure that the corresponding `Spree::RefundReason` exists in
  # the database with that name.
  # config.refund_reason_name = "Stripe refund"
end

# solidus_stripe 5 is written against Stripe's 2022-11-15 API (the version the
# stripe gem 8.x targets). Without this, requests use the Stripe account's
# default version, and newer accounts default to versions that reject the
# `payment_method_types` parameter the extension sends when creating a
# PaymentIntent. Check this when upgrading solidus_stripe or the stripe gem.
require "stripe"
Stripe.api_version = "2022-11-15"

# Stripe keys live in the encrypted credentials (bin/rails credentials:edit):
#
#   stripe:
#     test:
#       publishable_key: pk_test_...
#       secret_key: sk_test_...
#       webhook_secret: whsec_...   # optional until webhooks are set up
#     live:
#       publishable_key: pk_live_...
#       secret_key: sk_live_...
#       webhook_secret: whsec_...
#
# Production uses the live keys and everywhere else uses the test keys, so a
# real card can never be charged from a laptop. The SOLIDUS_STRIPE_* env vars
# override them if set. In the admin, add a Stripe payment method and pick
# "solidus_stripe_env_credentials" as its preference source.
stripe_keys = Rails.application.credentials.dig(:stripe, Rails.env.production? ? :live : :test) || {}
stripe_secret_key = ENV["SOLIDUS_STRIPE_API_KEY"].presence || stripe_keys[:secret_key]

if stripe_secret_key.present?
  Spree::Config.static_model_preferences.add(
    "SolidusStripe::PaymentMethod",
    "solidus_stripe_env_credentials",
    api_key: stripe_secret_key,
    publishable_key: ENV["SOLIDUS_STRIPE_PUBLISHABLE_KEY"].presence || stripe_keys[:publishable_key],
    test_mode: stripe_secret_key.start_with?("sk_test_"),
    webhook_endpoint_signing_secret: ENV["SOLIDUS_STRIPE_WEBHOOK_SIGNING_SECRET"].presence || stripe_keys[:webhook_secret].to_s
  )
end
