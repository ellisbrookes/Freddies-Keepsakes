# frozen_string_literal: true

namespace :backup do
  desc "Make a backup now, into BACKUP_DIR"
  task now: :environment do
    puts "Backup written to #{ShopBackup.new.run}"
  end

  desc "Check a backup folder can be restored: backup:verify[/path/to/2026-12-12-0300]"
  task :verify, [ :folder ] => :environment do |_task, args|
    abort "Give the backup folder, e.g. bin/rails 'backup:verify[/backups/2026-12-12-0300]'" if args[:folder].blank?

    manifest = ShopBackup.verify!(args[:folder])
    puts "OK: #{args[:folder]} (made #{manifest["created_at"]})"
    manifest["counts"].each { |table, count| puts "  #{table.ljust(22)} #{count}" }
    puts "  photos                 #{manifest["blob_keys"].size}"
  end
end
