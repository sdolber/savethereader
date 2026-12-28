# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_28_000002) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "entries", force: :cascade do |t|
    t.bigint "feed_id", null: false
    t.string "guid", null: false
    t.string "title", null: false
    t.string "url"
    t.string "author"
    t.text "content"
    t.datetime "published_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "last_seen_at", default: -> { "CURRENT_TIMESTAMP" }, null: false
    t.index ["feed_id", "created_at"], name: "index_entries_on_feed_id_and_created_at"
    t.index ["feed_id", "guid"], name: "index_entries_on_feed_id_and_guid", unique: true
    t.index ["feed_id", "published_at", "id"], name: "index_entries_on_feed_id_and_published_at_and_id"
  end

  create_table "entry_reads", force: :cascade do |t|
    t.bigint "subscription_id", null: false
    t.bigint "entry_id", null: false
    t.datetime "created_at", null: false
    t.index ["entry_id"], name: "index_entry_reads_on_entry_id"
    t.index ["subscription_id", "entry_id"], name: "index_entry_reads_on_subscription_id_and_entry_id", unique: true
  end

  create_table "feeds", force: :cascade do |t|
    t.string "title", null: false
    t.string "url", null: false
    t.string "site_url"
    t.string "etag"
    t.string "last_modified"
    t.datetime "last_fetched_at"
    t.datetime "next_fetch_at", default: -> { "CURRENT_TIMESTAMP" }, null: false
    t.integer "failure_count", default: 0, null: false
    t.string "last_error"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "content_digest"
    t.datetime "content_changed_at"
    t.index ["next_fetch_at"], name: "index_feeds_on_next_fetch_at"
    t.index ["url"], name: "index_feeds_on_url", unique: true
  end

  create_table "groups", force: :cascade do |t|
    t.uuid "user_id", null: false
    t.string "name", null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "user_id, lower((name)::text)", name: "index_groups_on_user_id_and_lower_name", unique: true
  end

  create_table "subscriptions", force: :cascade do |t|
    t.uuid "user_id", null: false
    t.bigint "feed_id", null: false
    t.bigint "group_id"
    t.datetime "caught_up_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["feed_id"], name: "index_subscriptions_on_feed_id"
    t.index ["group_id"], name: "index_subscriptions_on_group_id"
    t.index ["user_id", "feed_id"], name: "index_subscriptions_on_user_id_and_feed_id", unique: true
  end

  create_table "users", id: :uuid, default: nil, force: :cascade do |t|
    t.string "email", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  add_foreign_key "entries", "feeds", on_delete: :cascade
  add_foreign_key "entry_reads", "entries", on_delete: :cascade
  add_foreign_key "entry_reads", "subscriptions", on_delete: :cascade
  add_foreign_key "groups", "users", on_delete: :cascade
  add_foreign_key "subscriptions", "feeds", on_delete: :cascade
  add_foreign_key "subscriptions", "groups", on_delete: :nullify
  add_foreign_key "subscriptions", "users", on_delete: :cascade
end
