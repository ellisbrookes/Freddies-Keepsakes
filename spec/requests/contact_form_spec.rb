# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

RSpec.describe "Contact form", type: :request do
  let!(:store) { create(:store, mail_from_address: "hello@freddieskeepsakes.co.uk") }

  # The form was shown 30 seconds ago, as if a person filled it in.
  let(:form_started) { ContactMessage.started_token(30.seconds.ago) }

  let(:valid_params) do
    {
      form_started: form_started,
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
      post "/contact", params: { form_started:, contact_message: valid_params[:contact_message].merge(email: "nope", topic: "", message: "hi") }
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
    post "/contact", params: { form_started:, contact_message: { name: "", email: "", message: "", website: "" } }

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
      post "/contact", params: { form_started:, contact_message: valid_params[:contact_message].merge(website: "http://spam.example") }
    }.not_to have_enqueued_mail

    expect(response).to redirect_to("/contact#contact-form")
  end

  describe "spam protection" do
    def post_message(overrides = {}, started: form_started, extra: {})
      post "/contact", params: { form_started: started, contact_message: valid_params[:contact_message].merge(overrides) }.merge(extra)
    end

    it "quietly drops a message sent within seconds of the page loading" do
      expect { post_message({}, started: ContactMessage.started_token(1.second.ago)) }.not_to have_enqueued_mail

      expect(response).to redirect_to("/contact#contact-form")
    end

    it "asks a person to send again if the timing field is missing or altered" do
      expect { post_message({}, started: "tampered") }.not_to have_enqueued_mail

      expect(response).to have_http_status(:unprocessable_content)
      expect(page_text).to include("Please press Send message again.")
      expect(Nokogiri::HTML(response.body).at_css("input[name='form_started']")["value"]).to be_present
    end

    it "quietly drops a message with a link in the name" do
      expect { post_message({ name: "Cheap pills http://pills.example" }) }.not_to have_enqueued_mail
    end

    it "refuses a message with lots of links, and says why" do
      links = "See https://a.example/x and https://b.example/y and www.c.example please"
      expect { post_message({ message: links }) }.not_to have_enqueued_mail

      expect(response).to have_http_status(:unprocessable_content)
      expect(page_text).to include("Please include no more than 2 links.")
    end

    it "still lets a customer include a link or two" do
      expect { post_message({ message: "Like this one: https://example.com/dino-top please!" }) }.to have_enqueued_mail(ContactMailer, :new_message)
    end

    it "sends likely spam on with a warning in the subject, so nothing real is lost" do
      post_message({ message: "We can get your website on the first page of Google with our SEO services." })

      perform_enqueued_jobs
      expect(ActionMailer::Base.deliveries.last.subject).to start_with("[Possible spam] Contact form:")
    end

    it "limits each visitor to 5 messages in 10 minutes" do
      5.times { post_message }
      expect { post_message }.not_to have_enqueued_mail

      expect(response).to redirect_to("/contact#contact-form")
      expect(flash[:alert]).to include("You've sent a few messages in a short time")
    end

    context "with the Turnstile box switched on" do
      before do
        allow(Turnstile).to receive_messages(site_key: "site-key", secret_key: "secret-key")
      end

      it "shows the box on the form" do
        get "/contact"

        box = Nokogiri::HTML(response.body).at_css("[data-controller='turnstile']")
        expect(box["data-turnstile-site-key-value"]).to eq("site-key")
      end

      it "sends the message when Cloudflare says the visitor passed" do
        allow(Turnstile).to receive(:verify).with("good-token", remote_ip: "127.0.0.1").and_return(true)

        expect { post_message({}, extra: { "cf-turnstile-response" => "good-token" }) }.to have_enqueued_mail(ContactMailer, :new_message)
      end

      it "asks the visitor to complete the check when it didn't pass" do
        allow(Turnstile).to receive(:verify).and_return(false)

        expect { post_message({}, extra: { "cf-turnstile-response" => "bad-token" }) }.not_to have_enqueued_mail
        expect(response).to have_http_status(:unprocessable_content)
        expect(page_text).to include("Please complete the check above the Send button")
        expect(Nokogiri::HTML(response.body).at_css("input[name='contact_message[message]'], textarea[name='contact_message[message]']").text).to include("door sign")
      end
    end

    it "leaves the box off when no Turnstile keys are set" do
      get "/contact"

      expect(Nokogiri::HTML(response.body).at_css("[data-controller='turnstile']")).to be_nil
    end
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
