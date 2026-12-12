# frozen_string_literal: true

# Handles the contact form on /contact (app/views/pages/contact.html.erb).
class ContactMessagesController < StoreController
  open_during_coming_soon

  include AttemptLimits

  limit_attempts to: 5, within: 10.minutes, only: :create, back_to: "/contact#contact-form",
    message: "You've sent a few messages in a short time. Please try again in a few minutes."

  def create
    @contact_message = ContactMessage.new(contact_message_params)
    seconds = ContactMessage.seconds_since(params[:form_started])

    if @contact_message.spam? || (seconds && seconds < ContactMessage::MIN_SECONDS)
      # Look successful so bots don't learn the trap, but send nothing.
      redirect_to contact_page_path(anchor: "contact-form"), flash: { contact_sent: true }
    elsif seconds.nil?
      # Missing or altered timing field: a bot, or a page left open from before
      # an update. A person just has to press send again.
      render_form alert: "Sorry, something went wrong there. Please press Send message again."
    elsif !@contact_message.valid?
      render_form
    elsif !Turnstile.verify(params[Turnstile::TOKEN_PARAM], remote_ip: request.remote_ip)
      render_form alert: "Please complete the check above the Send button, then send your message again."
    else
      ContactMailer.new_message(@contact_message.attributes.except("website"), current_store).deliver_later
      redirect_to contact_page_path(anchor: "contact-form"), flash: { contact_sent: true }
    end
  end

  private

  def contact_message_params
    params.expect(contact_message: [ :name, :email, :topic, :order_number, :message, :website ])
  end

  def render_form(alert: nil)
    @contact_form_alert = alert
    @title = PagesController::PAGES.fetch("contact")[:title]
    render "pages/contact", status: :unprocessable_content
  end

  def accurate_title
    @title
  end
end
