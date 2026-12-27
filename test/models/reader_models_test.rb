require "test_helper"

class ReaderModelsTest < ActiveSupport::TestCase
  test "feed urls are unique web addresses" do
    assert_not Feed.new(title: "Copy", url: feeds(:news).url).valid?
    assert_not Feed.new(title: "File", url: "file:///etc/passwd").valid?
    assert_not Feed.new(title: "Script", url: "javascript:alert(1)//\nhttp://x.example").valid?
    assert Feed.new(title: "New", url: "https://new.example.com/rss").valid?
  end

  test "a guid is unique within its feed only" do
    assert_not feeds(:news).entries.new(guid: "headline-1", title: "Again").valid?
    assert feeds(:blog).entries.new(guid: "headline-1", title: "Other feed").valid?
  end

  test "group names are unique per user, ignoring case" do
    assert_not users(:ana).groups.new(name: " tech ").valid?
    assert users(:ana).groups.new(name: "Music").valid?
  end

  test "a user subscribes to a feed once" do
    assert_not users(:ana).subscriptions.new(feed: feeds(:news)).valid?
    assert users(:ana).subscriptions.new(feed: feeds(:blog)).valid?
  end

  test "a subscription can't go in someone else's group" do
    subscription = subscriptions(:ana_news)
    subscription.group = groups(:ben_tech)
    assert_not subscription.valid?
  end

  test "deleting a group keeps its subscriptions" do
    groups(:ana_tech).destroy!
    assert_nil subscriptions(:ana_news).reload.group_id
  end

  test "an entry is read once, and only through its own feed" do
    subscription = subscriptions(:ana_news)
    subscription.entry_reads.create!(entry: entries(:headline))
    assert_not subscription.entry_reads.new(entry: entries(:headline)).valid?
    assert_not subscription.entry_reads.new(entry: entries(:post)).valid?
  end

  test "deleting a user leaves shared feeds alone" do
    assert_no_difference(-> { Feed.count }) { users(:ana).destroy! }
    assert_equal 1, Subscription.count
  end
end
