class Subscription < ApplicationRecord
  belongs_to :user
  belongs_to :feed
  belongs_to :group, optional: true
  has_many :entry_reads, dependent: :delete_all

  validates :feed_id, uniqueness: { scope: :user_id }
  validate :group_belongs_to_user

  private
    def group_belongs_to_user
      errors.add(:group, "isn't yours") if group && group.user_id != user_id
    end
end
