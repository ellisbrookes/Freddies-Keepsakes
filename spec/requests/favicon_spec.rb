# frozen_string_literal: true

require "rails_helper"

# Browsers and crawlers ask for /favicon.ico even though the layout links
# favicon.png, so it should exist rather than 404.
RSpec.describe "favicon.ico", type: :request do
  it "is a real icon file" do
    get "/favicon.ico"

    expect(response).to have_http_status(:ok)
    expect(response.body.byteslice(0, 4).bytes).to eq([ 0, 0, 1, 0 ])
  end
end
