# frozen_string_literal: true

# /sitemap.xml for search engines. Not a StoreController, so the coming-soon
# gate doesn't replace it with the HTML page. While coming-soon mode is on it
# lists only the homepage and the pages that stay open (contact and policies),
# since every other shop URL shows the coming-soon page.
class SitemapsController < ActionController::Base
  helper SeoHelper

  def show
    @urls = [ { path: "/", changefreq: "weekly", priority: "1.0" } ]

    unless coming_soon?
      @urls << { path: "/store", changefreq: "weekly", priority: "0.9" }
      @urls << { path: "/products", changefreq: "weekly", priority: "0.8" }

      Spree::Product.available.find_each do |product|
        @urls << { path: helpers.product_path(product), lastmod: product.updated_at, priority: "0.7" }
      end

      Spree::Taxon.where.not(parent_id: nil).find_each do |taxon|
        @urls << { path: helpers.nested_taxons_path(taxon.permalink), lastmod: taxon.updated_at, priority: "0.6" }
      end
    end

    PagesController::PAGES.each_key do |slug|
      @urls << { path: "/#{slug}", changefreq: slug == "contact" ? "monthly" : "yearly", priority: slug == "contact" ? "0.5" : "0.3" }
    end

    expires_in 1.hour, public: true
    render formats: :xml
  end

  private

  def coming_soon?
    ENV["COMING_SOON"] == "true"
  end
end
