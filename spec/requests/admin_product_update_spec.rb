# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

RSpec.describe "Admin product edit form", type: :request do
  let!(:store) { create(:store) }
  let!(:admin) { create(:admin_user, password: "secret123", password_confirmation: "secret123") }
  let!(:product) { create(:product) }
  let!(:taxons) { create_list(:taxon, 2) }
  let!(:option_types) { create_list(:option_type, 2) }

  before do
    post spree.admin_create_new_session_path,
      params: { spree_user: { email: admin.email, password: "secret123" } }
  end

  # The legacy edit page sends taxons and option types as comma-separated strings.
  it "saves the taxons and option types chosen on the edit page" do
    patch "/admin/products/#{product.slug}", params: {
      product: {
        name: product.name,
        taxon_ids: taxons.map(&:id).join(","),
        option_type_ids: option_types.map(&:id).join(",")
      }
    }

    expect(response).to redirect_to(spree.edit_admin_product_path(product))
    product.reload
    expect(product.taxon_ids).to match_array(taxons.map(&:id))
    expect(product.option_type_ids).to match_array(option_types.map(&:id))
  end

  it "still lets the product list discontinue and reactivate products" do
    put "/admin/products/discontinue", params: { id: [ product.id ] }

    expect(product.reload.discontinue_on).to be_present

    put "/admin/products/activate", params: { id: [ product.id ] }

    expect(product.reload.discontinue_on).to be_nil
  end
end
