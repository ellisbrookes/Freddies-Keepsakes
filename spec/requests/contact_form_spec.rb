# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

RSpec.describe "Contact form", type: :request do
  let!(:store) { create(:store, mail_from_address: "hello@freddieskeepsakes.co.uk") }

  let(:valid_params) do
    {
      contact_message: {
        name: "Sarah",
        email: "sarah@example.com",
        topic: "A personalised order",
        order_number: "",
        message: "Could I get a door sign with two names on it?",
        website: ""
      }
    }
  end

  def page_text
    Nokogiri::HTML(response.body).at_css("main").text.squish
  end

  it "shows the form on the contact page" do
    get "/contact"

    expect(response).to have_http_status(:ok)
    form = Nokogiri::HTML(response.body).at_css("form#new_contact_message, form[action^='/contact']")
    expect(form).to be_present
    expect(page_text).to include("A personalised order", "Send message")
  end

  it "emails a valid message to the shop and thanks the customer" do
    expect {
      post "/contact", params: valid_params
    }.to have_enqueued_mail(ContactMailer, :new_message)

    expect(response).to redirect_to("/contact#contact-form")
    follow_redirect!
    expect(page_text).to include("Thank you, your message is on its way")
    expect(page_text).not_to include("Send message")
  end

  it "shows what needs fixing and keeps what was typed" do
    expect {
      post "/contact", params: { contact_message: valid_params[:contact_message].merge(email: "nope", topic: "", message: "hi") }
    }.not_to have_enqueued_mail

    expect(response).to have_http_status(:unprocessable_content)
    expect(page_text).to include(
      "Please enter an email address I can reply to.",
      "Please choose what your message is about.",
      "Please write a message of at least 10 characters."
    )
    expect(Nokogiri::HTML(response.body).at_css("input[name='contact_message[name]']")["value"]).to eq("Sarah")
  end

  it "explains every box that was left empty" do
    post "/contact", params: { contact_message: { name: "", email: "", message: "", website: "" } }

    expect(response).to have_http_status(:unprocessable_content)
    expect(page_text).to include(
      "Please check the highlighted boxes below.",
      "Please tell me your name.",
      "Please enter an email address I can reply to.",
      "Please choose what your message is about.",
      "Please write a message of at least 10 characters."
    )
  end

  it "lets the shop's own messages show instead of the browser's pop-ups" do
    get "/contact"

    form = Nokogiri::HTML(response.body).at_css("form[action^='/contact']")
    expect(form["novalidate"]).to be_present
  end

  it "quietly drops messages from bots that fill in the hidden field" do
    expect {
      post "/contact", params: { contact_message: valid_params[:contact_message].merge(website: "http://spam.example") }
    }.not_to have_enqueued_mail

    expect(response).to redirect_to("/contact#contact-form")
  end

  it "does not show the thank-you note as a stray flash message on other pages" do
    post "/contact", params: valid_params
    follow_redirect!

    expect(response.body).not_to include('class="flash contact_sent"')
  end
end

RSpec.describe ContactMailer, type: :mailer do
  let(:store) { create(:store, name: "Freddies Keepsakes", mail_from_address: "hello@freddieskeepsakes.co.uk") }
  let(:message) do
    ContactMessage.new(name: "Sarah", email: "sarah@example.com", topic: "An existing order",
      order_number: "R123456789", message: "Has my order been sent yet?")
  end

  it "goes to the shop's mailbox with Reply-To set to the customer" do
    mail = described_class.new_message(message.attributes, store)

    expect(mail.to).to eq([ "hello@freddieskeepsakes.co.uk" ])
    expect(mail.reply_to).to eq([ "sarah@example.com" ])
    expect(mail.subject).to eq("Contact form: An existing order from Sarah")
    expect(mail.body.encoded).to include("Order:  R123456789", "Has my order been sent yet?")
  end
end
