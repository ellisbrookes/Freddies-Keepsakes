# frozen_string_literal: true

class OrdersController < StoreController
  helper "spree/products", "orders"

  respond_to :html

  def show
    @order = Spree::Order.find_by!(number: params[:id])
    authorize! :show, @order, params[:token] || cookies.signed[:guest_token]
  end

  # The PDF invoice, for whoever can see the order: its customer (signed in,
  # or a guest with the order's token or cookie) and admins.
  def invoice
    @order = Spree::Order.complete.find_by!(number: params[:id])
    authorize! :show, @order, params[:token] || cookies.signed[:guest_token]

    pdf = OrderInvoicePdf.new(@order)
    send_data pdf.render, filename: pdf.filename, type: "application/pdf", disposition: "inline"
  end

  private

  def accurate_title
    t("spree.order_number", number: @order.number)
  end
end
