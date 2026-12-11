# Styles Stripe's card form (it renders inside Stripe's own iframe, so the
# site's CSS can't reach it) with the shop's colours from tailwind.config.js.
# https://stripe.com/docs/elements/appearance-api
module StripeAppearanceHelper
  def stripe_appearance(dark: false)
    {
      theme: dark ? "night" : "stripe",
      variables: {
        colorPrimary: dark ? "#78D5D7" : "#17748A",     # accent-300 / primary
        colorBackground: dark ? "#38434F" : "#FFFFFF",  # light-black / white card
        colorText: dark ? "#F4EEE4" : "#28313B",        # sand / slate ink
        colorTextSecondary: dark ? "#C7CCC7" : "#566475",
        colorDanger: dark ? "#F68050" : "#B42318",
        fontFamily: '"Inter", system-ui, -apple-system, "Segoe UI", sans-serif',
        fontSizeBase: "16px",
        borderRadius: "10px",
        spacingUnit: "4px"
      },
      rules: {
        ".Input": {
          border: dark ? "1px solid #566475" : "1px solid #D9D2C5",
          boxShadow: "none"
        },
        ".Input:focus": {
          border: dark ? "1px solid #78D5D7" : "1px solid #17748A",
          boxShadow: dark ? "0 0 0 3px rgba(120, 213, 215, 0.25)" : "0 0 0 3px rgba(23, 116, 138, 0.15)"
        },
        ".Tab": {
          border: dark ? "1px solid #566475" : "1px solid #D9D2C5",
          boxShadow: "none"
        },
        ".Tab--selected": {
          backgroundColor: dark ? "#38434F" : "#FFFFFF",
          color: dark ? "#78D5D7" : "#17748A",
          border: dark ? "1px solid #78D5D7" : "1px solid #17748A",
          boxShadow: dark ? "0 0 0 1px #78D5D7" : "0 0 0 1px #17748A"
        },
        ".Label": {
          fontWeight: "500"
        }
      }
    }
  end
end
