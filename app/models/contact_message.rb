# frozen_string_literal: true

# A message sent from the contact form on /contact. Not stored: it is emailed
# to the shop's mailbox by ContactMailer, with Reply-To set to the customer.
#
# Spam protection, on top of the Turnstile box and the per-visitor limit:
# - spam? is a trap: a hidden field only bots fill in, or a link in the name.
#   Those are dropped without a word, so bots don't learn what caught them.
# - More than MAX_LINKS links in the message is refused with a message, so a
#   real customer can edit and resend.
# - possible_spam? spots common spam wording. Those still reach the shop, with
#   "[Possible spam]" in the subject, so a real message is never lost.
# - started_token / seconds_since time the form: anything sent within
#   MIN_SECONDS of the page loading wasn't typed by a person.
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
  validate :not_too_many_links

  MAX_LINKS = 2
  MIN_SECONDS = 3
  LINK = %r{https?://|www\.|\b[a-z0-9-]+\.(?:com|net|org|ru|cn|xyz|top|io|biz|info)/}i
  SPAM_WORDS = /
    \b(?:crypto(?:currency)?|bitcoin|forex|casino|betting|viagra|cialis|porn|escort|
    payday\ loans?|backlinks?|guest\ posts?|seo\ (?:services?|agency|expert)|
    first\ page\ of\ google|rank(?:ing)?\ your\ (?:website|site)|increase\ your\ (?:traffic|sales)|
    web\ ?design\ services|lead\ generation|unsubscribe)\b
  /ix

  def spam?
    website.present? || name.to_s.match?(LINK)
  end

  def possible_spam?
    [ name, message ].join(" ").match?(SPAM_WORDS)
  end

  class << self
    # A signed timestamp for the form, so a reply can tell how long it took.
    def started_token(now = Time.current)
      verifier.generate(now.to_f)
    end

    # Seconds since the form was shown, or nil if the token is missing or was
    # tampered with.
    def seconds_since(token, now = Time.current)
      started = verifier.verified(token.to_s)
      started && now.to_f - started.to_f
    end

    private

    def verifier
      Rails.application.message_verifier(:contact_form)
    end
  end

  private

  def not_too_many_links
    return if message.to_s.scan(LINK).size <= MAX_LINKS

    errors.add(:message, :too_many_links, message: "has too many links")
  end
end
