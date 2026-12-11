# frozen_string_literal: true

# Handles the contact form on /contact (app/views/pages/contact.html.erb).
class ContactMessagesController < StoreController
  open_during_coming_soon

  rate_limit to: 5, within: 10.minutes, only: :create,
    with: -> { redirect_to contact_page_path(anchor: "contact-form"), alert: "You've sent a few messages in a short time. Please try again in a few minutes." }

  def create
    @contact_message = ContactMessage.new(contact_message_params)

    if @contact_message.spam?
      # Look successful so bots don't learn the trap, but send nothing.
      redirect_to contact_page_path(anchor: "contact-form"), flash: { contact_sent: true }
    elsif @contact_message.valid?
      ContactMailer.new_message(@contact_message.attributes.except("website"), current_store).deliver_later
      redirect_to contact_page_path(anchor: "contact-form"), flash: { contact_sent: true }
    else
      @title = PagesController::PAGES.fetch("contact")[:title]
      render "pages/contact", status: :unprocessable_content
    end
  end

  private

  def contact_message_params
    params.expect(contact_message: [ :name, :email, :topic, :order_number, :message, :website ])
  end

  def accurate_title
    @title
  end
end
