# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

RSpec.describe "Limits on repeated attempts", type: :request do
  let!(:store) { create(:store) }
  let!(:user) { create(:user, email: "jess@example.com", password: "a-long-secret-1") }

  def wrong_sign_in(path)
    post path, params: { spree_user: { email: "jess@example.com", password: "guess" } }
  end

  it "stops a visitor guessing shop passwords after 10 tries" do
    10.times { wrong_sign_in("/login") }
    expect(flash[:alert].to_s).not_to include("Too many")

    wrong_sign_in("/login")
    expect(response).to redirect_to("/login")
    expect(flash[:alert]).to eq("Too many sign-in attempts. Please wait a few minutes and try again.")
  end

  it "stops a visitor guessing the admin password after 10 tries, even if the 11th is right" do
    10.times { wrong_sign_in("/admin/login") }

    post "/admin/login", params: { spree_user: { email: "jess@example.com", password: "a-long-secret-1" } }
    expect(response).to redirect_to("/admin/login")
    expect(flash[:alert]).to include("Too many sign-in attempts")
  end

  it "counts each visitor separately" do
    10.times { wrong_sign_in("/login") }

    post "/login", params: { spree_user: { email: "jess@example.com", password: "a-long-secret-1" } },
      headers: { "REMOTE_ADDR" => "203.0.113.77" }
    expect(flash[:alert].to_s).not_to include("Too many")
  end

  it "limits password reset requests to 5 every 15 minutes, on the shop and admin" do
    { "/password/recover" => "/password/recover", "/admin/password/recover" => "/admin/password/recover" }.each do |path, back|
      AttemptLimits::TEST_STORE.clear
      5.times { post path, params: { spree_user: { email: "jess@example.com" } } }
      post path, params: { spree_user: { email: "jess@example.com" } }

      expect(response).to redirect_to(back)
      expect(flash[:alert]).to include("Too many password reset requests")
    end
  end

  it "limits new accounts to 5 an hour from one visitor" do
    5.times do |i|
      post "/user", params: { spree_user: { email: "new#{i}@example.com", password: "a-long-secret-1", password_confirmation: "a-long-secret-1" } }
    end
    post "/user", params: { spree_user: { email: "new9@example.com", password: "a-long-secret-1", password_confirmation: "a-long-secret-1" } }

    expect(response).to redirect_to("/user/sign_up")
    expect(Spree::User.where(email: "new9@example.com")).to be_empty
  end
end
