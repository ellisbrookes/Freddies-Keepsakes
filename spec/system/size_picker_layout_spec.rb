# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

RSpec.describe "Size picker layout", :js, type: :system do
  SIZES = {
    "0-3m" => "0-3 months", "3-6m" => "3-6 months", "6-12m" => "6-12 months",
    "12-18m" => "12-18 months", "18-24m" => "18-24 months", "2-3y" => "2-3 years",
    "3-4y" => "3-4 years", "4-5y" => "4-5 years", "5-6y" => "5-6 years",
    "7-8y" => "7-8 years", "9-10y" => "9-10 years"
  }.freeze

  let!(:store) { create(:store) }
  let!(:product) do
    size = create(:option_type, name: "size", presentation: "Size")
    product = create(:product, name: "Kids Dino Pyjamas", price: 19.99, option_types: [ size ])
    SIZES.each_with_index do |(name, presentation), i|
      value = create(:option_value, option_type: size, name:, presentation:, position: i + 1)
      create(:variant, product:, option_values: [ value ], price: 19.99)
    end
    product
  end

  after { page.driver.browser.manage.window.resize_to(1800, 1400) }

  # Every size button must sit inside the picker and the window, with no
  # sideways scrolling.
  def size_layout
    page.evaluate_script(<<~JS)
      (() => {
        const picker = document.querySelector(".optionTypeSize");
        const box = picker.getBoundingClientRect();
        const buttons = [...picker.querySelectorAll(".selection-items")].map(el => el.getBoundingClientRect());
        return {
          count: buttons.length,
          pickerRight: box.right,
          widestRight: Math.max(...buttons.map(b => b.right)),
          windowWidth: window.innerWidth,
          pageWidth: document.documentElement.scrollWidth
        };
      })()
    JS
  end

  { phone: [ 375, 800 ], desktop: [ 1280, 900 ] }.each do |device, (width, height)|
    it "fits all the sizes on a #{device}" do
      page.driver.browser.manage.window.resize_to(width, height)
      visit product_path(product)

      layout = size_layout
      if ENV["SCREENSHOT_DIR"]
        page.driver.browser.manage.window.resize_to(width, 1600)
        page.save_screenshot(File.join(ENV["SCREENSHOT_DIR"], "sizes-#{device}.png"))
      end

      expect(layout["count"]).to eq(SIZES.size)
      expect(layout["widestRight"]).to be <= layout["pickerRight"]
      expect(layout["widestRight"]).to be <= layout["windowWidth"]
      expect(layout["pageWidth"]).to be <= layout["windowWidth"]
    end
  end
end
