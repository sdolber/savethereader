class CreateReaderTables < ActiveRecord::Migration[8.1]
  def change
    # The id is the Supabase Auth user id, so there is no database default.
    create_table :users, id: :uuid, default: nil do |t|
      t.string :email, null: false
      t.timestamps
    end

    create_table :feeds do |t|
      t.string :title, null: false
      t.string :url, null: false, index: { unique: true }
      t.string :site_url
      t.string :etag
      t.string :last_modified
      t.datetime :last_fetched_at
      t.datetime :next_fetch_at, null: false, default: -> { "CURRENT_TIMESTAMP" }, index: true
      t.integer :failure_count, null: false, default: 0
      t.string :last_error
      t.timestamps
    end

    create_table :entries do |t|
      t.references :feed, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.string :guid, null: false
      t.string :title, null: false
      t.string :url
      t.string :author
      t.text :content
      t.datetime :published_at
      t.timestamps
      t.index %i[feed_id guid], unique: true
      t.index %i[feed_id created_at]
    end

    create_table :groups do |t|
      t.references :user, type: :uuid, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.string :name, null: false
      t.integer :position, null: false, default: 0
      t.timestamps
      t.index "user_id, lower(name)", unique: true, name: "index_groups_on_user_id_and_lower_name"
    end

    create_table :subscriptions do |t|
      t.references :user, type: :uuid, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.references :feed, null: false, foreign_key: { on_delete: :cascade }
      t.references :group, foreign_key: { on_delete: :nullify }
      # Entries that arrived up to this time count as read.
      t.datetime :caught_up_at
      t.timestamps
      t.index %i[user_id feed_id], unique: true
    end

    create_table :entry_reads do |t|
      t.references :subscription, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.references :entry, null: false, foreign_key: { on_delete: :cascade }
      t.datetime :created_at, null: false
      t.index %i[subscription_id entry_id], unique: true
    end
  end
end
