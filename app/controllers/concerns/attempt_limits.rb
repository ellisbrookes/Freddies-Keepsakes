# frozen_string_literal: true

# Limits how often one visitor (by IP address, see config/cloudflare_ips.rb)
# can try something, such as signing in, so passwords can't be guessed by
# brute force. Over the limit, they're sent back to the form with a message.
module AttemptLimits
  extend ActiveSupport::Concern

  # Rails.cache is a null store in tests, which never counts anything, so tests
  # get their own store. Elsewhere rate_limit uses Rails.cache (Solid Cache).
  TEST_STORE = ActiveSupport::Cache::MemoryStore.new if Rails.env.test?

  class_methods do
    def limit_attempts(to:, within:, only:, back_to:, message:)
      options = { to:, within:, only:, with: -> { redirect_to back_to, alert: message } }
      options[:store] = TEST_STORE if Rails.env.test?
      rate_limit(**options)
    end
  end
end
