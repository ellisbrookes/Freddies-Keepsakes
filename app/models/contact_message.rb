# frozen_string_literal: true

# A message sent from the contact form on /contact. Not stored: it is emailed
# to the shop's mailbox by ContactMailer, with Reply-To set to the customer.
class ContactMessage
  include ActiveModel::Model
  include ActiveModel::Attributes

  TOPICS = [
    "A personalised order",
    "A pre-order",
    "An existing order",
    "Delivery or returns",
    "Something else"
  ].freeze

  attribute :name, :string
  attribute :email, :string
  attribute :topic, :string
  attribute :order_number, :string
  attribute :message, :string
  # Honeypot: hidden from people, so only bots fill it in.
  attribute :website, :string

  validates :name, presence: true, length: { maximum: 100 }
  validates :email, presence: true, length: { maximum: 254 },
    format: { with: URI::MailTo::EMAIL_REGEXP, message: "doesn't look like an email address" }
  validates :topic, inclusion: { in: TOPICS, message: "needs choosing" }
  validates :order_number, length: { maximum: 30 }
  validates :message, presence: true, length: { minimum: 10, maximum: 5000 }

  def spam?
    website.present?
  end
end
