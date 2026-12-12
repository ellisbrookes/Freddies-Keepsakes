# frozen_string_literal: true

# Runs every night from config/recurring.yml. A failure raises, so it shows up
# as a failed job in the logs instead of passing silently.
class NightlyBackupJob < ApplicationJob
  queue_as :default

  def perform
    folder = ShopBackup.new.run
    Rails.logger.info("[backup] wrote #{folder}")
  end
end
