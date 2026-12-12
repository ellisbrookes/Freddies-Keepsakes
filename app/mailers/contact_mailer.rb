# frozen_string_literal: true

# Emails a contact form message to the shop's mailbox. Replying in the mail
# app goes straight to the customer.
class ContactMailer < Spree::BaseMailer
  # contact_message_attributes is ContactMessage#attributes: plain values, so the
  # email can be queued and sent in the background.
  def new_message(contact_message_attributes, store)
    contact_message = ContactMessage.new(contact_message_attributes)
    @message = contact_message
    @store = store
    mail to: from_address(store),
      from: from_address(store),
      reply_to: email_address_with_name(contact_message.email, contact_message.name),
      subject: "#{"[Possible spam] " if contact_message.possible_spam?}Contact form: #{contact_message.topic} from #{contact_message.name}"
  end
end
