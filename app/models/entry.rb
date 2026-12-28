class Entry < ApplicationRecord
  belongs_to :feed
  has_many :entry_reads, dependent: :delete_all

  validates :title, presence: true
  validates :guid, presence: true, uniqueness: { scope: :feed_id }

  UNREAD = <<~SQL.squish.freeze
    (subscriptions.caught_up_at IS NULL OR entries.created_at > subscriptions.caught_up_at)
    AND NOT EXISTS (SELECT 1 FROM entry_reads WHERE entry_reads.subscription_id = subscriptions.id AND entry_reads.entry_id = entries.id)
  SQL

  # The entries of these subscriptions. Read state belongs to a subscription, so
  # the scopes below need this one.
  scope :followed_by, ->(subscriptions) do
    joins("INNER JOIN subscriptions ON subscriptions.feed_id = entries.feed_id").where(subscriptions: { id: subscriptions.select(:id) })
  end
  scope :unread, -> { where(UNREAD) }
  scope :with_read_state, -> { select("entries.*", "subscriptions.id AS subscription_id", "(#{UNREAD}) AS unread") }

  # Read or not, older entries are deleted. See PurgeOldEntriesJob.
  def self.keep_for = Integer(ENV.fetch("KEEP_ENTRIES_DAYS", 90)).days
end
