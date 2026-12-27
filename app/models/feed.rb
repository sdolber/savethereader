# A feed is shared by everyone subscribed to it, so it's fetched only once.
class Feed < ApplicationRecord
  has_many :entries, dependent: :delete_all
  has_many :subscriptions, dependent: :destroy

  validates :title, presence: true
  validates :url, presence: true, uniqueness: true, length: { maximum: 2000 },
    format: { with: %r{\Ahttps?://[^\s/]+\S*\z}i, message: "must be a web address" }
end
