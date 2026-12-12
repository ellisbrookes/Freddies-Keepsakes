# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Visitor addresses behind Cloudflare" do
  # The same RemoteIp middleware and trusted proxies the app runs with.
  def remote_ip_for(remote_addr:, forwarded_for: nil)
    app = ->(env) { [ 200, {}, [ env["action_dispatch.remote_ip"].to_s ] ] }
    middleware = ActionDispatch::RemoteIp.new(app, true, Rails.application.config.action_dispatch.trusted_proxies)
    env = Rack::MockRequest.env_for("/", "REMOTE_ADDR" => remote_addr)
    env["HTTP_X_FORWARDED_FOR"] = forwarded_for if forwarded_for
    middleware.call(env).last.first
  end

  it "uses the visitor's address when the request came through Cloudflare and kamal-proxy" do
    # Visitor -> Cloudflare (adds the visitor) -> kamal-proxy (adds Cloudflare) -> app
    expect(remote_ip_for(remote_addr: "172.18.0.2", forwarded_for: "203.0.113.9, 104.16.1.1")).to eq("203.0.113.9")
  end

  it "works for visitors on IPv6 and Cloudflare's IPv6 servers too" do
    expect(remote_ip_for(remote_addr: "172.18.0.2", forwarded_for: "2001:db8::42, 2606:4700::1")).to eq("2001:db8::42")
  end

  it "ignores a forged address from someone who skips Cloudflare" do
    # Hits the server directly, pretending to be 198.51.100.1. kamal-proxy adds their real address.
    expect(remote_ip_for(remote_addr: "172.18.0.2", forwarded_for: "198.51.100.1, 192.0.2.50")).to eq("192.0.2.50")
  end
end
