# frozen_string_literal: true

# Search engine and link-preview tags shared by the storefront and the
# coming-soon page: absolute URLs, Open Graph tags and the JSON-LD that tells
# Google the site's name and logo.
module SeoHelper
  # The public address of the site. In production APP_HOST (config/deploy.yml)
  # is the real domain, so links are right even behind the SSL proxy.
  def site_base_url
    host = ENV["APP_HOST"].presence
    host ? "https://#{host}" : request.base_url
  end

  def site_url(path = "/")
    "#{site_base_url}#{path}"
  end

  def site_image_url(source)
    "#{site_base_url}#{image_path(source)}"
  end

  # Name variants people type into Google, all pointing at the same site.
  def site_alternate_names(store)
    [ "Freddies Keepsakes", "Freddie's Keepsakes", "freddieskeepsakes", store.name ].uniq - [ store.name ]
  end

  # WebSite + Organization structured data
  # (https://developers.google.com/search/docs/appearance/site-names).
  def site_structured_data(store)
    data = {
      "@context" => "https://schema.org",
      "@graph" => [
        {
          "@type" => "WebSite",
          "@id" => site_url("/#website"),
          "name" => store.name,
          "alternateName" => site_alternate_names(store),
          "url" => site_url
        },
        {
          "@type" => "Organization",
          "@id" => site_url("/#organization"),
          "name" => store.name,
          "url" => site_url,
          "logo" => site_image_url("logo_keepsakes.png"),
          "description" => "Personalised gifts made with love: dino pyjamas, personalised tops, door signs, taggies and tumblers."
        }
      ]
    }
    tag.script(data.to_json.html_safe, type: "application/ld+json") # rubocop:disable Rails/OutputSafety
  end

  # Open Graph / Twitter tags, so shared links show the illustration and name.
  def social_meta_tags(title:, description:, url:, image: "hero.jpg")
    safe_join([
      tag.meta(property: "og:type", content: "website"),
      tag.meta(property: "og:site_name", content: current_store.name),
      tag.meta(property: "og:title", content: title),
      tag.meta(property: "og:description", content: description),
      tag.meta(property: "og:url", content: url),
      tag.meta(property: "og:image", content: site_image_url(image)),
      tag.meta(property: "og:locale", content: "en_GB"),
      tag.meta(name: "twitter:card", content: "summary_large_image")
    ], "\n")
  end
end
