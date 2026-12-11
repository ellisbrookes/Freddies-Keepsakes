# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

RSpec.describe "Search engine setup", type: :request do
  let!(:store) { create(:store, name: "Freddies Keepsakes") }

  def structured_data
    script = Nokogiri::HTML(response.body).at_css('script[type="application/ld+json"]')
    JSON.parse(script.text)
  end

  def sitemap_paths
    Nokogiri::XML(response.body).remove_namespaces!.css("url loc").map { |loc| URI(loc.text).path }
  end

  context "when COMING_SOON is on" do
    around do |example|
      previous = ENV["COMING_SOON"]
      ENV["COMING_SOON"] = "true"
      example.run
    ensure
      ENV["COMING_SOON"] = previous
    end

    it "lets Google index the coming-soon page and names the site" do
      get "/"

      page = Nokogiri::HTML(response.body)
      expect(page.at_css('meta[name="robots"]')).to be_nil
      expect(page.at_css("title").text).to eq("Freddies Keepsakes · Personalised gifts, made with love")
      expect(page.at_css('meta[property="og:image"]')["content"]).to match(%r{\Ahttp://www\.example\.com/assets/hero.*\.jpg\z})

      website, organization = structured_data["@graph"]
      expect(website).to include("@type" => "WebSite", "name" => "Freddies Keepsakes", "url" => "http://www.example.com/")
      expect(website["alternateName"]).to include("freddieskeepsakes")
      expect(organization).to include("@type" => "Organization", "name" => "Freddies Keepsakes")
      expect(organization["logo"]).to start_with("http://www.example.com/assets/logo_keepsakes")
    end

    it "gives the open pages their own canonical link on the real domain" do
      previous = ENV["APP_HOST"]
      ENV["APP_HOST"] = "freddieskeepsakes.co.uk"

      get "/contact"

      expect(Nokogiri::HTML(response.body).at_css('link[rel="canonical"]')["href"]).to eq("http://freddieskeepsakes.co.uk/contact")
    ensure
      ENV["APP_HOST"] = previous
    end

    it "points every shop URL at the homepage" do
      get "/products"

      expect(Nokogiri::HTML(response.body).at_css('link[rel="canonical"]')["href"]).to eq("http://www.example.com/")
    end

    it "serves an XML sitemap with the homepage and the pages that stay open" do
      create(:product, name: "Dino pyjamas", slug: "dino-pyjamas")

      get "/sitemap.xml"

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("application/xml")
      expect(sitemap_paths.first).to eq("/")
      expect(sitemap_paths).to include("/contact", "/privacy-policy")
      expect(sitemap_paths).not_to include("/store", "/products", "/products/dino-pyjamas")
    end
  end

  context "when the shop is live" do
    it "lists the shop, products, categories and info pages in the sitemap" do
      product = create(:product, name: "Dino pyjamas", slug: "dino-pyjamas")
      taxon = create(:taxon, name: "Pyjamas")

      get "/sitemap.xml"

      expect(sitemap_paths).to include("/", "/store", "/products", "/products/dino-pyjamas", "/t/#{taxon.permalink}", "/contact", "/delivery")
      expect(sitemap_paths).not_to include("/cart", "/checkout")
      expect(product).to be_present
    end

    it "keeps real pagination but not tracking or route parameters in canonical links" do
      get "/products", params: { page: 2, utm_source: "facebook" }
      expect(Nokogiri::HTML(response.body).at_css('link[rel="canonical"]')["href"]).to end_with("/products/?page=2")

      get "/delivery"
      expect(Nokogiri::HTML(response.body).at_css('link[rel="canonical"]')["href"]).to end_with("/delivery")
    end

    it "names the site on the homepage" do
      get "/"

      expect(structured_data["@graph"].first).to include("@type" => "WebSite", "name" => "Freddies Keepsakes")
    end

    it "uses the real domain for links when APP_HOST is set" do
      previous = ENV["APP_HOST"]
      ENV["APP_HOST"] = "freddieskeepsakes.co.uk"

      get "/sitemap.xml"

      expect(Nokogiri::XML(response.body).remove_namespaces!.css("url loc").first.text).to eq("https://freddieskeepsakes.co.uk/")
    ensure
      ENV["APP_HOST"] = previous
    end
  end

  it "tells crawlers where the sitemap is and keeps them out of the admin" do
    robots = Rails.public_path.join("robots.txt").read

    expect(robots).to include("Sitemap: https://freddieskeepsakes.co.uk/sitemap.xml", "Disallow: /admin")
  end
end
