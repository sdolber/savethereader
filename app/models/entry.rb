class Entry < ApplicationRecord
  belongs_to :feed
  has_many :entry_reads, dependent: :delete_all

  validates :title, presence: true
  validates :guid, presence: true, uniqueness: { scope: :feed_id }, length: { maximum: 2000 }
end
