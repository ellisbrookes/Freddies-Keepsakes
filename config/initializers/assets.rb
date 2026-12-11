# Be sure to restart your server when you modify this file.

# Version of your assets, change this if you want to expire all your assets.
Rails.application.config.assets.version = "1.0"

# Add additional assets to the asset load path.
# Rails.application.config.assets.paths << Emoji.images_path
Rails.application.config.assets.precompile += [ "solidus_starter_frontend_manifest.js" ]
Rails.application.config.assets.paths << Rails.root.join("app", "assets", "stylesheets", "fonts")

# Always write the precompiled asset index to the same file. By default Sprockets
# gives it a random name, and Kamal's asset bridging (asset_path in
# config/deploy.yml) keeps the previous deploy's files alongside the new ones.
# With two indexes present Sprockets picks the first alphabetically, which can
# be the old one, so new pages end up linked to old CSS. With a fixed name the
# new build's index is the one in the new asset volume, since Kamal copies the
# old files in without overwriting.
Rails.application.config.assets.manifest = Rails.root.join("public", "assets", ".sprockets-manifest.json").to_s
