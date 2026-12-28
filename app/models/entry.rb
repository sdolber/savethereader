class Entry < ApplicationRecord
  belongs_to :feed
  has_many :entry_reads, dependent: :delete_all

  validates :title, presence: true
  validates :guid, presence: true, uniqueness: { scope: :feed_id }

  # Read or not, older entries are deleted. See PurgeOldEntriesJob.
  def self.keep_for = Integer(ENV.fetch("KEEP_ENTRIES_DAYS", 90)).days
end
