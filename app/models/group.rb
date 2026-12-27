class Group < ApplicationRecord
  belongs_to :user
  has_many :subscriptions, dependent: :nullify

  normalizes :name, with: -> { _1.strip }
  validates :name, length: { in: 1..50 }, uniqueness: { scope: :user_id, case_sensitive: false }
end
