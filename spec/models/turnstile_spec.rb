# frozen_string_literal: true

require "rails_helper"

RSpec.describe Turnstile do
  let(:http) { instance_double(Net::HTTP) }

  def cloudflare_says(json)
    allow(Net::HTTP).to receive(:start).and_yield(http)
    allow(http).to receive(:post).and_return(instance_double(Net::HTTPOK, body: json))
  end

  it "is off without keys, and lets everything through" do
    expect(described_class).not_to be_enabled
    expect(described_class.verify(nil)).to be(true)
  end

  context "with keys" do
    before { allow(described_class).to receive_messages(site_key: "site", secret_key: "secret") }

    it "refuses a form with no token" do
      expect(described_class.verify("")).to be(false)
    end

    it "asks Cloudflare with the secret, the token and the visitor's address" do
      cloudflare_says(%({"success":true}))

      expect(described_class.verify("tok", remote_ip: "203.0.113.9")).to be(true)
      expect(http).to have_received(:post).with("/turnstile/v0/siteverify", "secret=secret&response=tok&remoteip=203.0.113.9", anything)
    end

    it "refuses a token Cloudflare rejects" do
      cloudflare_says(%({"success":false,"error-codes":["invalid-input-response"]}))

      expect(described_class.verify("tok")).to be(false)
    end

    it "lets the message through if Cloudflare can't be reached" do
      allow(Net::HTTP).to receive(:start).and_raise(Net::OpenTimeout)

      expect(described_class.verify("tok")).to be(true)
    end
  end
end
