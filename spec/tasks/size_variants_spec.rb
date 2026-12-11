# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

Rails.application.load_tasks unless defined?(SizeVariantCreator)

RSpec.describe SizeVariantCreator do
  let!(:store) { create(:store) }
  let!(:size) { create(:option_type, name: "size", presentation: "Size") }
  let!(:small) { create(:option_value, option_type: size, name: "0-3m", presentation: "0-3 months", position: 1) }
  let!(:medium) { create(:option_value, option_type: size, name: "3-6m", presentation: "3-6 months", position: 2) }
  let!(:product) { create(:product, slug: "blanket", sku: "BLK", price: 25) }
  let(:out) { StringIO.new }

  def run(**options)
    described_class.new(products: "blanket", out: out, **options).run
  end

  it "changes nothing on a dry run" do
    expect { run }.not_to change(Spree::Variant, :count)
    expect(product.reload.option_types).to be_empty
    expect(out.string).to include("DRY RUN", "add  0-3 months")
  end

  it "creates one variant per size with the product's price and links the option type" do
    run(apply: true)

    product.reload
    expect(product.option_types).to eq([ size ])
    expect(product.variants.map(&:options_text)).to contain_exactly("Size: 0-3 months", "Size: 3-6 months")
    expect(product.variants.map(&:sku)).to contain_exactly("BLK-0-3m", "BLK-3-6m")
    expect(product.variants.map { |v| v.price.to_f }).to all(eq(25.0))
  end

  it "skips sizes that already have a variant, so it can run twice" do
    run(apply: true)

    expect { run(apply: true) }.not_to change(Spree::Variant, :count)
    expect(out.string).to include("skip 0-3 months")
  end

  it "only uses the sizes asked for" do
    run(apply: true, sizes: "3-6m")

    expect(product.reload.variants.map(&:options_text)).to eq([ "Size: 3-6 months" ])
  end

  it "sets stock when asked" do
    run(apply: true, stock: "5")

    expect(product.reload.variants.map(&:total_on_hand)).to all(eq(5))
  end

  it "refuses unknown products and sizes" do
    expect { described_class.new(products: "nope", out: out).run }.to raise_error(ArgumentError, /nope/)
    expect { run(sizes: "99y") }.to raise_error(ArgumentError, /99y/)
  end
end
