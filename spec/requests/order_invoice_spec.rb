# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

RSpec.describe "Order invoice download", type: :request do
  include Warden::Test::Helpers

  let!(:store) { create(:store) }
  let(:order) { create(:completed_order_with_totals, store: store, user: nil, email: "guest@example.com") }

  after { Warden.test_reset! }

  it "sends the PDF to a guest with the order's token" do
    get order_invoice_path(order, token: order.guest_token)

    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq("application/pdf")
    expect(response.headers["Content-Disposition"]).to include("invoice-#{order.number}.pdf")
    expect(response.body).to start_with("%PDF")
  end

  it "doesn't send someone else's invoice" do
    get order_invoice_path(order, token: "not-the-token")

    expect(response).not_to have_http_status(:ok)
    expect(response.body).not_to start_with("%PDF")
  end

  it "sends the PDF to the signed-in customer who placed the order" do
    user = create(:user)
    order.update!(user: user)
    login_as(user, scope: :spree_user)

    get order_invoice_path(order)

    expect(response).to have_http_status(:ok)
    expect(response.body).to start_with("%PDF")
  end

  it "has a download button on the order page" do
    get order_path(order, token: order.guest_token)

    expect(response.body).to include("Download invoice (PDF)",
                                     order_invoice_path(order, token: order.guest_token))
  end
end
