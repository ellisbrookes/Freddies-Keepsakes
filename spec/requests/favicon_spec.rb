# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

RSpec.describe "Site icons", type: :request do
  let!(:store) { create(:store) }

  def version_of(file)
    Digest::SHA256.file(Rails.public_path.join(file)).hexdigest.first(8)
  end

  # Browsers and crawlers ask for /favicon.ico even though the layouts link
  # favicon.png, so it should exist rather than 404.
  it "serves favicon.ico as a real icon file" do
    get "/favicon.ico"

    expect(response).to have_http_status(:ok)
    expect(response.body.byteslice(0, 4).bytes).to eq([ 0, 0, 1, 0 ])
  end

  # Cloudflare and browsers keep public files for a year, so the links carry a
  # version from the file's contents and a new icon gets a new address.
  shared_examples "links the icons with a content version" do
    it "adds the version to the tab and home-screen icon links" do
      get "/"

      expect(response.body).to include(%(href="/favicon.png?v=#{version_of("favicon.png")}"))
      expect(response.body).to include(%(href="/apple-touch-icon.png?v=#{version_of("apple-touch-icon.png")}"))
    end
  end

  context "on the shop" do
    include_examples "links the icons with a content version"
  end

  context "on the coming soon page" do
    around do |example|
      previous = ENV["COMING_SOON"]
      ENV["COMING_SOON"] = "true"
      example.run
    ensure
      ENV["COMING_SOON"] = previous
    end

    include_examples "links the icons with a content version"
  end

  it "still serves the icon at its versioned address" do
    get "/favicon.png?v=#{version_of("favicon.png")}"

    expect(response).to have_http_status(:ok)
    expect(response.body.b).to eq(File.binread(Rails.public_path.join("favicon.png")))
  end
end
