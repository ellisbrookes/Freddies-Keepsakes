# frozen_string_literal: true

require "net/http"

# Cloudflare Turnstile: the "verify you're human" box on the contact form.
# Most people just see a tick; bots get stopped. The page shows the widget,
# which adds a one-time token to the form, and .verify asks Cloudflare whether
# that token is genuine.
#
# Keys come from credentials (turnstile.site_key / turnstile.secret_key) or
# the TURNSTILE_SITE_KEY / TURNSTILE_SECRET_KEY environment variables. Without
# them the box is left off, so the form still works. Development uses
# Cloudflare's published test keys, which always pass. Tests leave it off
# unless they stub the keys.
class Turnstile
  VERIFY_URL = URI("https://challenges.cloudflare.com/turnstile/v0/siteverify")
  SCRIPT_URL = "https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit"
  TOKEN_PARAM = "cf-turnstile-response"

  # https://developers.cloudflare.com/turnstile/troubleshooting/testing/
  TEST_SITE_KEY = "1x00000000000000000000AA"
  TEST_SECRET_KEY = "1x0000000000000000000000000000000AA"

  class << self
    def site_key
      return if Rails.env.test? # off in tests unless a test switches it on

      ENV["TURNSTILE_SITE_KEY"].presence ||
        Rails.application.credentials.dig(:turnstile, :site_key).presence ||
        (TEST_SITE_KEY if Rails.env.development?)
    end

    def secret_key
      return if Rails.env.test? # off in tests unless a test switches it on

      ENV["TURNSTILE_SECRET_KEY"].presence ||
        Rails.application.credentials.dig(:turnstile, :secret_key).presence ||
        (TEST_SECRET_KEY if Rails.env.development?)
    end

    def enabled?
      site_key.present? && secret_key.present?
    end

    # True if the token is genuine, or if the box is switched off. If Cloudflare
    # can't be reached it lets the message through (the trap field, timing check
    # and spam filter still apply) instead of locking real customers out.
    def verify(token, remote_ip: nil)
      return true unless enabled?
      return false if token.blank?

      body = URI.encode_www_form(secret: secret_key, response: token, remoteip: remote_ip.to_s)
      response = Net::HTTP.start(VERIFY_URL.host, VERIFY_URL.port, use_ssl: true, open_timeout: 5, read_timeout: 5) do |http|
        http.post(VERIFY_URL.path, body, "Content-Type" => "application/x-www-form-urlencoded")
      end
      JSON.parse(response.body)["success"] == true
    rescue Net::OpenTimeout, Net::ReadTimeout, SocketError, SystemCallError, OpenSSL::SSL::SSLError, JSON::ParserError => e
      Rails.logger.warn("[turnstile] couldn't check with Cloudflare, letting the message through: #{e.class}: #{e.message}")
      true
    end
  end
end
