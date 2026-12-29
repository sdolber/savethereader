class Subscription < ApplicationRecord
  belongs_to :user
  belongs_to :feed
  belongs_to :group, optional: true
  has_many :entry_reads, dependent: :delete_all

  # Someone following a feed we already have isn't handed its whole history.
  before_create { self.caught_up_at ||= self.class.default_caught_up_at }

  validates :feed_id, uniqueness: { scope: :user_id }
  validate :group_belongs_to_user

  def self.default_caught_up_at = 1.week.ago

  # Marks everything that arrived up to a moment as read, for any number of
  # subscriptions. Stories that arrived since the page was loaded stay unread.
  def self.catch_up(up_to)
    transaction do
      where("caught_up_at IS NULL OR caught_up_at < ?", up_to).update_all(caught_up_at: up_to)
      # The marks for single stories are now redundant.
      EntryRead.where(subscription_id: select(:id)).joins(:entry).where(entries: { created_at: ..up_to }).delete_all
    end
  end

  def self.unread_counts
    Entry.followed_by(all).unread.group("subscriptions.id").count
  end

  private
    def group_belongs_to_user
      errors.add(:group, "isn't yours") if group && group.user_id != user_id
    end
end
