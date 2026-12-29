# A copy of what can't be fetched again: who follows what, and in which groups.
# Stories come back from their feeds, and logins belong to Supabase.
class Backup
  VERSION = 1

  def self.create
    users = User.order(:created_at).includes(:groups, subscriptions: %i[feed group]).map do |user|
      {
        email: user.email,
        groups: user.groups.sort_by(&:position).map(&:name),
        feeds: user.subscriptions.map { |s| { url: s.feed.url, title: s.feed.title, site_url: s.feed.site_url, group: s.group&.name } }
      }
    end
    ActiveSupport::Gzip.compress({ version: VERSION, created_at: Time.current, users: }.to_json)
  end

  # Matches people by email, because their ids change in a new Supabase project.
  # Leaves anyone who already has feeds or groups alone, so it's safe to repeat.
  # Returns what happened to each email address.
  def self.restore(data)
    backup = JSON.parse(ActiveSupport::Gzip.decompress(data))
    raise ArgumentError, "Unknown backup version #{backup["version"].inspect}" unless backup["version"] == VERSION

    ids = supabase_ids
    backup["users"].to_h do |saved|
      id = ids[saved["email"].downcase]
      [ saved["email"], id ? restore_user(id, saved) : :no_account ]
    end
  end

  class << self
    private
      def supabase_ids
        ApplicationRecord.connection.select_rows("SELECT lower(email), id FROM auth.users WHERE email IS NOT NULL").to_h
      end

      def restore_user(id, saved)
        ApplicationRecord.transaction do
          user = User.find_or_create_by!(id:) { |u| u.email = saved["email"] }
          next :already_has_feeds if user.subscriptions.exists? || user.groups.exists?

          groups = saved["groups"].each_with_index.to_h { |name, position| [ name, user.groups.create!(name:, position:) ] }
          saved["feeds"].each do |f|
            feed = Feed.find_or_create_by!(url: f["url"]) { |new_feed| new_feed.assign_attributes(f.slice("title", "site_url")) }
            user.subscriptions.create!(feed:, group: groups[f["group"]])
          end
          :restored
        end
      end
  end
end
