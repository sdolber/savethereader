class AddRefreshTracking < ActiveRecord::Migration[8.1]
  def change
    change_table :feeds, bulk: true do |t|
      t.string :content_digest
      t.datetime :content_changed_at
    end
    # Lets old entries be deleted without coming back: see PurgeOldEntriesJob.
    add_column :entries, :last_seen_at, :datetime, null: false, default: -> { "CURRENT_TIMESTAMP" }
  end
end
