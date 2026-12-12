# frozen_string_literal: true

require "ipaddr"

# Cloudflare's servers, from https://www.cloudflare.com/ips/ (checked
# 2026-12-12). Every visitor reaches the shop through one of these, so Rails
# trusts them as proxies and reads the visitor's real address from the
# X-Forwarded-For header they add. Without this, request.remote_ip is a
# Cloudflare server, and per-visitor limits lump strangers together.
#
# A request that skips Cloudflare and hits the server directly isn't from one
# of these, so its own address is used and a forged header is ignored.
#
# This needs kamal-proxy to pass the header on: forward_headers: true in
# config/deploy.yml.
#
# Cloudflare rarely changes the list; if it does, update it here.
module CloudflareIps
  RANGES = %w[
    173.245.48.0/20 103.21.244.0/22 103.22.200.0/22 103.31.4.0/22
    141.101.64.0/18 108.162.192.0/18 190.93.240.0/20 188.114.96.0/20
    197.234.240.0/22 198.41.128.0/17 162.158.0.0/15 104.16.0.0/13
    104.24.0.0/14 172.64.0.0/13 131.0.72.0/22
    2400:cb00::/32 2606:4700::/32 2803:f800::/32 2405:b500::/32
    2405:8100::/32 2a06:98c0::/29 2c0f:f248::/32
  ].map { |range| IPAddr.new(range) }.freeze
end
