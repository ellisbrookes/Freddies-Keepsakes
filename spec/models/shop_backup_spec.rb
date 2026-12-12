# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

RSpec.describe ShopBackup, truncation: true do
  let(:backup_dir) { Pathname(Dir.mktmpdir("backups")) }
  let!(:order) { create(:completed_order_with_totals) }
  let!(:blob) do
    ActiveStorage::Blob.create_and_upload!(io: StringIO.new("photo bytes"), filename: "dino.jpg", content_type: "image/jpeg")
  end

  after { FileUtils.rm_rf(backup_dir) }

  def run_backup(at: Time.utc(2026, 12, 12, 3, 0))
    described_class.new(dir: backup_dir.to_s, now: at).run
  end

  it "writes a dated folder with the database, the photos and a manifest" do
    folder = run_backup

    expect(folder.basename.to_s).to eq("2026-12-12-0300")
    expect(folder.children.map { |f| f.basename.to_s }).to contain_exactly("production.sqlite3", "files.tar.gz", "manifest.json")
    expect(backup_dir.children.map { |f| f.basename.to_s }).to eq([ "2026-12-12-0300" ]) # no half-written folder left
  end

  it "can be restored: the copied database holds the order and the archive holds the photo" do
    folder = run_backup

    restored = SQLite3::Database.new(folder.join("production.sqlite3").to_s, readonly: true)
    expect(restored.get_first_value("PRAGMA integrity_check")).to eq("ok")
    expect(restored.get_first_value("SELECT email FROM spree_orders WHERE number = ?", [ order.number ])).to eq(order.reload.email)
    restored.close

    Dir.mktmpdir do |out|
      system("tar", "-xzf", folder.join("files.tar.gz").to_s, "-C", out, exception: true)
      photo = Dir.glob("#{out}/**/#{blob.key}").first
      expect(photo).to be_present
      expect(File.read(photo)).to eq("photo bytes")
    end
  end

  it "records what's in it, and passes its own restore check" do
    manifest = described_class.verify!(run_backup)

    expect(manifest["counts"]).to include("spree_orders" => Spree::Order.count, "active_storage_blobs" => 1)
    expect(manifest["blob_keys"]).to eq([ blob.key ])
  end

  it "fails the restore check if a file has been damaged" do
    folder = run_backup
    File.open(folder.join("production.sqlite3"), "r+b") { |f| f.seek(2000); f.write("garbage") }

    expect { described_class.verify!(folder) }.to raise_error(ShopBackup::Error, /checksum/)
  end

  it "keeps the newest 7 and deletes older ones" do
    9.times { |i| run_backup(at: Time.utc(2026, 12, 1 + i, 3, 0)) }

    expect(backup_dir.children.map { |f| f.basename.to_s }.sort).to eq((3..9).map { |d| format("2026-12-%02d-0300", d) })
  end

  it "refuses to run without somewhere to put the backups" do
    expect { described_class.new(dir: nil) }.to raise_error(ShopBackup::Error, /BACKUP_DIR/)
    expect { described_class.new(dir: backup_dir.join("missing").to_s).run }.to raise_error(ShopBackup::Error, /doesn't exist/)
  end

  it "refuses to save a copy SQLite couldn't finish, such as during an open write" do
    ActiveRecord::Base.transaction do
      order.touch
      allow_any_instance_of(described_class).to receive(:sleep)

      expect { run_backup }.to raise_error(ShopBackup::Error, /didn't finish/)
    end
    expect(backup_dir.children).to be_empty
  end

  it "is scheduled every night" do
    schedule = YAML.load_file(Rails.root.join("config/recurring.yml"), aliases: true).dig("production", "nightly_backup")

    expect(schedule).to include("class" => "NightlyBackupJob", "schedule" => "every day at 3am Europe/London")
  end
end
