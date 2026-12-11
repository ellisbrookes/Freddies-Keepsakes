# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

RSpec.describe "Product cards on the shop page", :js, type: :system do
  let!(:store) { create(:store) }
  let!(:products) do
    [ "Kids Dino Pyjamas", "Personalised Mug", "Name Jumper" ].map do |name|
      create(:product, name:, price: 19.99).tap do |product|
        if ENV["CARD_IMAGE"]
          product.master.images.create!(attachment: File.open(ENV["CARD_IMAGE"]))
        end
      end
    end
  end
  let(:dino) { products.first }

  before { page.driver.browser.manage.window.resize_to(1280, 1000) }
  after { page.driver.browser.manage.window.resize_to(1800, 1400) }

  def card_for(product)
    page.find("#product_#{product.id}")
  end

  def screenshot(name)
    return unless ENV["SCREENSHOT_DIR"]

    page.save_screenshot(File.join(ENV["SCREENSHOT_DIR"], "#{name}.png"))
  end

  it "opens the product when you click anywhere on its card, not just the name" do
    visit products_path
    screenshot("cards")

    # Click the mouse where the price is. The price isn't part of the name
    # link, but the link is stretched over the whole card, so it gets the click.
    price = card_for(dino).find(".product-card_price")
    page.driver.browser.action.move_to(price.native).click.perform

    expect(page).to have_current_path(product_path(dino))
  end

  it "has one link per card, so keyboard users tab once per product" do
    visit products_path

    expect(card_for(dino)).to have_css("a", count: 1)
    expect(card_for(dino)).to have_link("Kids Dino Pyjamas", href: product_path(dino))
  end

  it "reacts when you hover over a card" do
    visit products_path
    expect(page.evaluate_script("matchMedia('(hover: hover)').matches")).to be(true)
    card = card_for(dino)
    before_style = page.evaluate_script("getComputedStyle(document.querySelector('#product_#{dino.id}')).boxShadow")

    card.hover
    sleep 0.4 # let the hover transition finish
    screenshot("cards-hover")
    after_style = page.evaluate_script("getComputedStyle(document.querySelector('#product_#{dino.id}')).boxShadow")

    expect(after_style).not_to eq(before_style)
  end
end
