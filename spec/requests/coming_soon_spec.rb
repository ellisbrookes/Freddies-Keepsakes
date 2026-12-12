# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

RSpec.describe "Coming soon page", type: :request do
  let!(:store) { create(:store) }

  context "when COMING_SOON is on" do
    around do |example|
      previous = ENV["COMING_SOON"]
      ENV["COMING_SOON"] = "true"
      example.run
    ensure
      ENV["COMING_SOON"] = previous
    end

    [ "/", "/store", "/products", "/t/clothing" ].each do |path|
      it "shows the coming soon page at #{path}" do
        get path

        expect(response).to have_http_status(:ok)
        expect(response).to render_template("coming_soon/show", layout: "layouts/coming_soon")
        expect(response.body).not_to include("noindex")
        expect(response.body).to include(%(<link rel="canonical" href="http://www.example.com/">))
        expect(response.body).not_to include(%(href="#{cart_path}"))
      end
    end

    it "links to the contact form with the pre-order topic" do
      get "/"

      link = Nokogiri::HTML(response.body).at_css('a[href^="/contact"]')
      expect(link.text.squish).to eq("Get in touch to pre-order")
      expect(link["href"]).to eq("/contact?topic=A+pre-order#contact-form")
    end

    it "keeps the contact form open, with the pre-order topic picked" do
      get "/contact", params: { topic: "A pre-order" }

      expect(response).to have_http_status(:ok)
      expect(response).to render_template("pages/contact", layout: "layouts/coming_soon_page")
      page = Nokogiri::HTML(response.body)
      expect(page.at_css('input[type="radio"][value="A pre-order"]')["checked"]).to be_present
      expect(page.at_css('a[href="/cart"]')).to be_nil
    end

    it "ignores a topic that isn't one of the choices" do
      get "/contact", params: { topic: "<script>" }

      expect(Nokogiri::HTML(response.body).css('input[type="radio"][checked]')).to be_empty
    end

    it "keeps the policy pages open and links them from the footer" do
      get "/privacy-policy"

      expect(response).to have_http_status(:ok)
      expect(response).to render_template("pages/privacy_policy", layout: "layouts/coming_soon_page")
      footer_links = Nokogiri::HTML(response.body).css("footer a").map { |a| a["href"] }
      expect(footer_links).to include("/contact", "/delivery", "/returns", "/terms")
    end

    it "sends pre-order messages from the contact form" do
      expect {
        post "/contact", params: { form_started: ContactMessage.started_token(30.seconds.ago), contact_message: { name: "Sarah", email: "sarah@example.com", topic: "A pre-order",
          message: "I'd love to pre-order the dino pyjamas.", website: "" } }
      }.to have_enqueued_mail(ContactMailer, :new_message)

      expect(response).to redirect_to("/contact#contact-form")
    end

    it "loads the scripts the contact form's Turnstile box needs" do
      allow(Turnstile).to receive_messages(site_key: "site-key", secret_key: "secret-key")

      get "/contact"

      html = Nokogiri::HTML(response.body)
      expect(html.at_css("[data-controller='turnstile']")).to be_present
      expect(html.at_css("script[type='importmap']")).to be_present
    end

    it "keeps the health check and sign-in working" do
      get "/up"
      expect(response).to have_http_status(:ok)

      get "/login"
      expect(response).to have_http_status(:ok)
      expect(response).not_to render_template("coming_soon/show")
    end

    it "lets signed-in admins see the real site" do
      admin = create(:admin_user)
      allow_any_instance_of(StoreController).to receive(:spree_current_user).and_return(admin)

      get "/"

      expect(response).to render_template("landing/index")
    end
  end

  it "shows the real site when COMING_SOON is off" do
    get "/"

    expect(response).to render_template("landing/index")
  end
end
