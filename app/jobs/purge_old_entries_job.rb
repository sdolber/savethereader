# Keeps the database small: Supabase's free plan allows 500 MB.
class PurgeOldEntriesJob < ApplicationJob
  def perform
    Feed.abandoned.find_each(&:destroy)

    # Entries still listed in their feed stay, or the next refresh would add them
    # again as new.
    Entry.joins(:feed)
      .where(created_at: ..Entry.keep_for.ago)
      .where("entries.last_seen_at < feeds.content_changed_at")
      .in_batches(of: 1000) { |batch| Entry.where(id: batch.pluck(:id)).delete_all }
  end
end
