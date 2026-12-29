require "test_helper"

class BackupTest < ActiveSupport::TestCase
  test "restores everyone's feeds and groups into a new Supabase project" do
    ana = users(:ana)
    ana.groups.create!(name: "Empty", position: 9)
    before = contents("ana@example.com")
    data = Backup.create
    assert_no_match "Hello", ActiveSupport::Gzip.decompress(data), "no stories"

    User.destroy_all
    Feed.destroy_all
    new_id = SecureRandom.uuid
    supabase_accounts "Ana@example.com" => new_id

    assert_equal({ "ana@example.com" => :restored, "ben@example.com" => :no_account }, Backup.restore(data))
    assert_equal before, contents("ana@example.com")
    assert_equal new_id, User.find_by!(email: "ana@example.com").id
    assert_equal Subscription.distinct.count(:feed_id), Feed.due.count, "the worker fetches the stories again"

    supabase_accounts "ben@example.com" => SecureRandom.uuid
    assert_equal({ "ana@example.com" => :already_has_feeds, "ben@example.com" => :restored }, Backup.restore(data))
  end

  test "refuses files it doesn't know" do
    assert_raises(ArgumentError) { Backup.restore(ActiveSupport::Gzip.compress({ version: 99 }.to_json)) }
  end

  private
    def contents(email)
      user = User.find_by!(email:)
      [ user.groups.order(:position).pluck(:name), user.subscriptions.includes(:feed, :group).map { |s| [ s.feed.url, s.feed.title, s.group&.name ] }.sort ]
    end

    # Supabase keeps accounts in its own schema, which tests don't have.
    def supabase_accounts(accounts)
      db = ApplicationRecord.connection
      db.execute "CREATE SCHEMA IF NOT EXISTS auth"
      db.execute "CREATE TABLE IF NOT EXISTS auth.users (id uuid, email varchar)"
      accounts.each { |email, id| db.execute "INSERT INTO auth.users (id, email) VALUES (#{db.quote(id)}, #{db.quote(email)})" }
    end
end
