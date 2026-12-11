# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

RSpec.describe "Product page layout", type: :request do
  let!(:store) { create(:store) }
  let!(:product) do
    create(:product, description: "First paragraph.\r\n\r\nSecond paragraph.\r\n\r\nThird paragraph.")
  end

  before { get product_path(product) }

  let(:page) { Nokogiri::HTML(response.body) }

  it "keeps the description's paragraphs inside one block, not spilled into the column" do
    description = page.at_css("[itemprop='description']")

    expect(description.name).to eq("div")
    expect(description.css("p").map(&:text)).to eq([ "First paragraph.", "Second paragraph.", "Third paragraph." ])
  end

  it "doesn't reserve an empty thumbnail column when there are no extra images" do
    expect(page.at_css("[data-js='product-thumbnail']")).to be_nil
    expect(page.at_css("[itemprop='description']").ancestors(".lg\\:col-span-6")).not_to be_empty
  end

  it "leaves out the You May Also Like section when there's nothing to show" do
    expect(response.body).not_to include("You May Also Like")
  end
end
