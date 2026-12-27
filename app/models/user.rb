# Supabase owns the account (auth.users). This row shares its id and is what
# the rest of our data hangs off.
class User < ApplicationRecord
  has_many :subscriptions, dependent: :destroy
  has_many :groups, dependent: :destroy
  has_many :feeds, through: :subscriptions

  validates :email, presence: true

  def self.sync_from_supabase(supabase_session)
    user = create_or_find_by!(id: supabase_session.user_id) { |u| u.email = supabase_session.email }
    user.update!(email: supabase_session.email)
    user
  end
end
