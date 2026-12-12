# frozen_string_literal: true

# The admin sign-in and password reset pages come from solidus_auth_devise.
# Limit them like the shop's own (see AttemptLimits), because the admin
# account is the one worth guessing.
module AdminSignInAttemptLimits
  module Sessions
    def self.prepended(base)
      base.include AttemptLimits
      base.limit_attempts to: 10, within: 5.minutes, only: :create, back_to: "/admin/login",
        message: "Too many sign-in attempts. Please wait a few minutes and try again."
    end

    Spree::Admin::UserSessionsController.prepend self
  end

  module Passwords
    def self.prepended(base)
      base.include AttemptLimits
      base.limit_attempts to: 5, within: 15.minutes, only: :create, back_to: "/admin/password/recover",
        message: "Too many password reset requests. Please wait a few minutes and try again."
    end

    Spree::Admin::UserPasswordsController.prepend self
  end
end
