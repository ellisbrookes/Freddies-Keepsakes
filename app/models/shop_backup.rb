# frozen_string_literal: true

require "open3"

# Makes a dated copy of the shop's data in BACKUP_DIR:
#
#   2026-12-12-0300/
#     production.sqlite3   products, orders, customers, settings
#     files.tar.gz         uploaded product photos (Active Storage)
#     manifest.json        what's in it, with checksums, for the restore check
#
# The database copy uses SQLite's online backup, so it is consistent even while
# the shop is taking orders. Each copy is written to a hidden folder and renamed
# when it is complete, so whatever pulls the folder never sees half a backup.
# The newest KEEP copies are kept and older ones deleted.
class ShopBackup
  KEEP = 7
  Error = Class.new(StandardError)

  attr_reader :dir

  def initialize(dir: ENV["BACKUP_DIR"], keep: KEEP, now: Time.current)
    raise Error, "BACKUP_DIR isn't set, so there's nowhere to put backups" if dir.blank?

    @dir = Pathname(dir)
    @storage_service = ActiveStorage::Blob.service
    @storage_root = Pathname(@storage_service.root)
    @keep = keep
    @now = now
  end

  # Returns the folder of the new backup.
  def run
    raise Error, "#{dir} doesn't exist or can't be written to" unless dir.directory? && dir.writable?

    name = @now.utc.strftime("%Y-%m-%d-%H%M")
    final = dir.join(name)
    work = dir.join(".#{name}.partial")
    FileUtils.rm_rf(work)
    work.mkpath

    copy_database(work.join("production.sqlite3"))
    archive_files(work.join("files.tar.gz"))
    work.join("manifest.json").write(JSON.pretty_generate(manifest(work)))
    ShopBackup.verify!(work)

    FileUtils.rm_rf(final)
    File.rename(work, final)
    prune
    final
  ensure
    FileUtils.rm_rf(work) if work&.exist?
  end

  # Checks a backup folder can be restored: the database opens and passes
  # SQLite's integrity check, its row counts match the manifest, and the files
  # archive is readable and holds every listed photo. Raises if anything's off.
  def self.verify!(folder)
    folder = Pathname(folder)
    manifest = JSON.parse(folder.join("manifest.json").read)

    manifest.fetch("checksums").each do |file, sum|
      actual = Digest::SHA256.file(folder.join(file)).hexdigest
      raise Error, "#{file} doesn't match its checksum" unless actual == sum
    end

    db = SQLite3::Database.new(folder.join("production.sqlite3").to_s, readonly: true)
    result = db.get_first_value("PRAGMA integrity_check")
    raise Error, "database integrity check failed: #{result}" unless result == "ok"

    manifest.fetch("counts").each do |table, count|
      raise Error, "unexpected table #{table} in manifest" unless COUNTED_TABLES.include?(table)

      actual = db.get_first_value(%(SELECT COUNT(*) FROM "#{table}"))
      raise Error, "#{table} has #{actual} rows, expected #{count}" unless actual == count
    end
    db.close

    listed, status = Open3.capture2("tar", "-tzf", folder.join("files.tar.gz").to_s)
    raise Error, "files.tar.gz can't be read" unless status.success?

    missing = manifest.fetch("blob_keys") - listed.lines.map { |line| File.basename(line.strip) }
    raise Error, "#{missing.size} photos missing from files.tar.gz" if missing.any?

    manifest
  end

  # The tables a restore should be checked against.
  COUNTED_TABLES = %w[spree_orders spree_users spree_products spree_variants spree_payments active_storage_blobs].freeze

  private

  # SQLite's online backup copies a consistent snapshot. It answers BUSY or
  # LOCKED if another connection is writing at that moment, so it retries for
  # a little while, and raises unless the copy finished.
  def copy_database(path)
    source = ActiveRecord::Base.connection.raw_connection
    target = SQLite3::Database.new(path.to_s)
    backup = SQLite3::Backup.new(target, "main", source, "main")
    retryable = [ SQLite3::Constants::ErrorCode::BUSY, SQLite3::Constants::ErrorCode::LOCKED ]
    result = nil
    50.times do
      result = backup.step(-1)
      break unless retryable.include?(result)

      sleep 0.2
    end
    backup.finish
    # The copy keeps the live database's WAL mode, which can leave recent pages
    # in a side file. Switching it back folds them in, so the backup is one
    # self-contained file.
    target.execute("PRAGMA journal_mode = DELETE") if result == SQLite3::Constants::ErrorCode::DONE
    target.close
    raise Error, "database copy didn't finish (SQLite code #{result})" unless result == SQLite3::Constants::ErrorCode::DONE
  end

  # The disk service keeps each upload under <root>/xx/yy/<key>. In production
  # the root is storage/, where the databases also live; they're left out, as
  # the copy above covers them.
  def archive_files(path)
    folders = !@storage_root.directory? ? [] : @storage_root.children.select { |child| child.directory? && child.basename.to_s.match?(/\A[0-9a-z]{2}\z/) }
    args = [ "tar", "-czf", path.to_s, "-C", @storage_root.to_s, "--", *folders.map { |f| f.basename.to_s } ]
    args = [ "tar", "-czf", path.to_s, "-T", "/dev/null" ] if folders.empty?
    _out, err, status = Open3.capture3(*args)
    raise Error, "couldn't archive uploaded files: #{err}" unless status.success?
  end

  def manifest(folder)
    db = SQLite3::Database.new(folder.join("production.sqlite3").to_s, readonly: true)
    tables = db.execute("SELECT name FROM sqlite_master WHERE type = 'table'").flatten
    counts = (COUNTED_TABLES & tables).index_with { |t| db.get_first_value(%(SELECT COUNT(*) FROM "#{t}")) }
    blob_keys = tables.include?("active_storage_blobs") ? db.execute("SELECT key FROM active_storage_blobs WHERE service_name = ?", [ @storage_service.name.to_s ]).flatten : []
    db.close

    {
      "created_at" => @now.utc.iso8601,
      "app_version" => ENV["KAMAL_VERSION"].presence || "unknown",
      "counts" => counts,
      "blob_keys" => blob_keys,
      "checksums" => %w[production.sqlite3 files.tar.gz].index_with { |f| Digest::SHA256.file(folder.join(f)).hexdigest }
    }
  end

  def prune
    backups = dir.children.select { |child| child.directory? && child.basename.to_s.match?(/\A\d{4}-\d{2}-\d{2}-\d{4}\z/) }
    backups.sort.reverse.drop(@keep).each { |old| FileUtils.rm_rf(old) }
  end
end
