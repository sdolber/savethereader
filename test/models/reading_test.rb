require "test_helper"

class ReadingTest < ActiveSupport::TestCase
  setup do
    @ana = subscriptions(:ana_news)
    @feed = feeds(:news)
    @feed.entries.delete_all
  end

  test "unread counts are per person" do
    ben = users(:ben).subscriptions.create!(feed: @feed)
    first, = add 3
    @ana.entry_reads.create!(entry: first)
    assert_equal({ @ana.id => 2 }, users(:ana).subscriptions.unread_counts)
    assert_equal 3, users(:ben).subscriptions.unread_counts[ben.id]
  end

  test "catching up spares newer stories, drops old marks and never goes back" do
    old, late = add(1, at: 2.hours.ago) + add(1, at: 1.minute.ago)
    @ana.entry_reads.create!(entry: old)
    users(:ana).subscriptions.catch_up(1.hour.ago)
    assert_equal [ late.id ], Entry.followed_by(users(:ana).subscriptions).unread.pluck(:id)
    assert_equal 0, EntryRead.count

    users(:ana).subscriptions.catch_up(3.days.ago)
    assert_in_delta 1.hour.ago, @ana.reload.caught_up_at, 5
  end

  test "following a feed we already have starts with its last week" do
    add 1, at: 1.month.ago
    add 1, at: 1.day.ago
    subscription = users(:ben).subscriptions.create!(feed: @feed)
    assert_equal 1, users(:ben).subscriptions.unread_counts[subscription.id]
  end

  test "pages neither skip nor repeat stories, even with equal dates and while reading" do
    entries = add(45, published: Time.zone.parse("2026-01-01"))
    seen, cursor = [], nil
    loop do
      page = StoryPage.new(users(:ana).subscriptions, show_read: false, after: cursor)
      seen += page.stories.map(&:id)
      EntryRead.insert_all(page.stories.map { |s| { subscription_id: s.subscription_id, entry_id: s.id } })
      break unless (cursor = page.next_cursor)
    end
    assert_equal entries.map(&:id).sort.reverse, seen
  end

  test "stories without a date keep the feed's order" do
    serve @feed.url => rss(item(guid: "first") + item(guid: "second") + item(guid: "third"))
    @feed.refresh
    assert_equal %w[first second third], StoryPage.new(users(:ana).subscriptions, show_read: true).stories.map(&:guid)
  end

  private
    def add(count, at: Time.current, published: at)
      Array.new(count) { @feed.entries.create!(guid: SecureRandom.hex, title: "Story", created_at: at, published_at: published) }
    end
end
