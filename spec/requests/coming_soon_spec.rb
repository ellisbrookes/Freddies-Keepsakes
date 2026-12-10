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

    [ "/", "/store", "/products", "/contact" ].each do |path|
      it "shows the coming soon page at #{path}" do
        get path

        expect(response).to have_http_status(:ok)
        expect(response).to render_template("coming_soon/show", layout: "layouts/coming_soon")
        expect(response.body).to include('name="robots" content="noindex"')
        expect(response.body).not_to include(%(href="#{cart_path}"))
      end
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
