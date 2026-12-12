# frozen_string_literal: true

# Links to the icons in public/ with a version tag taken from the file's
# contents, such as /favicon.png?v=1a2b3c4d.
#
# Files in public/ are served with a one-year cache header, so Cloudflare and
# browsers keep an icon for a long time. A new icon gets a new tag, so it's
# picked up as soon as it's deployed.
module IconHelper
  def versioned_public_path(file)
    IconHelper.versions[file] ||= begin
      path = Rails.public_path.join(file)
      path.exist? ? "/#{file}?v=#{Digest::SHA256.file(path).hexdigest.first(8)}" : "/#{file}"
    end
  end

  # Remembered for the life of the process, except in development where icons
  # may be regenerated while the server runs.
  def self.versions
    return {} if Rails.env.development?

    @versions ||= Concurrent::Map.new
  end
end
