# frozen_string_literal: true

require 'stripe'
require 'solidus_starter_frontend_spec_helper'

Dir["#{__dir__}/support/solidus_stripe/**/*.rb"].sort.each { |f| require f }

# The checkout specs talk to Stripe's test mode. They use the test keys from the
# encrypted credentials (or SOLIDUS_STRIPE_* env vars), and skip themselves
# where neither is available, such as CI without the master key.
stripe_test_keys = Rails.application.credentials.dig(:stripe, :test) || {}
ENV["SOLIDUS_STRIPE_API_KEY"] ||= stripe_test_keys[:secret_key]
ENV["SOLIDUS_STRIPE_PUBLISHABLE_KEY"] ||= stripe_test_keys[:publishable_key]

RSpec.configure do |config|
  config.include SolidusStripe::Webhook::RequestHelper, type: :webhook_request

  config.before(:each, :stripe_test_mode) do
    unless ENV["SOLIDUS_STRIPE_API_KEY"].to_s.start_with?("sk_test_", "rk_test_")
      skip "needs Stripe test keys (stripe.test in credentials, or SOLIDUS_STRIPE_API_KEY)"
    end
  end
end
