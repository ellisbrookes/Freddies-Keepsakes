# frozen_string_literal: true

# Attaches the PDF invoice to the order confirmation email. If the PDF can't
# be made, the email still goes out without it: the customer must always get
# their confirmation.
module OrderMailerInvoiceAttachment
  def confirm_email(order, resend = false)
    begin
      invoice = OrderInvoicePdf.new(order)
      attachments[invoice.filename] = { mime_type: "application/pdf", content: invoice.render }
    rescue StandardError => e
      Rails.logger.error("[OrderMailer] Couldn't attach the invoice for #{order.number}: #{e.class}: #{e.message}")
    end

    super
  end

  Spree::OrderMailer.prepend self
end
