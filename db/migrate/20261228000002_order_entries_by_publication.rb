class OrderEntriesByPublication < ActiveRecord::Migration[8.1]
  def up
    execute "UPDATE entries SET published_at = created_at WHERE published_at IS NULL"
    change_column_null :entries, :published_at, false
    add_index :entries, %i[feed_id published_at id]
  end

  def down
    remove_index :entries, %i[feed_id published_at id]
    change_column_null :entries, :published_at, true
  end
end
