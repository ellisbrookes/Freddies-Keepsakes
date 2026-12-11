# frozen_string_literal: true

# Shows the "coming soon" page instead of the shop while the site isn't live.
#
# Turn it on with COMING_SOON=true (see config/deploy.yml) and remove that line
# to launch. Admins who are signed in still see the real site, so the shop can be
# previewed before launch. The admin, sign-in pages and /up health check are not
# StoreControllers, so they keep working.
module ComingSoon
  extend ActiveSupport::Concern

  included do
    before_action :show_coming_soon, if: :coming_soon?
    helper_method :coming_soon?
  end

  class_methods do
    # Keeps a controller's pages open while coming-soon mode is on (the contact
    # form, so people can pre-order, and the policy pages it links to). They use
    # the simple coming-soon page layout instead of the shop's header and footer.
    def open_during_coming_soon
      skip_before_action :show_coming_soon
      layout -> { coming_soon? ? "coming_soon_page" : "storefront" }
    end
  end

  private

  def coming_soon?
    ENV["COMING_SOON"] == "true" && !spree_current_user&.has_spree_role?(:admin)
  end

  def show_coming_soon
    render "coming_soon/show", layout: "coming_soon"
  end
end
