# Marks one entry as read. "Mark all read" uses Subscription#caught_up_at instead.
class EntryRead < ApplicationRecord
  belongs_to :subscription
  belongs_to :entry

  validates :entry_id, uniqueness: { scope: :subscription_id }
  validate :entry_belongs_to_feed

  private
    def entry_belongs_to_feed
      return unless entry && subscription
      errors.add(:entry, "isn't in this feed") if entry.feed_id != subscription.feed_id
    end
end
