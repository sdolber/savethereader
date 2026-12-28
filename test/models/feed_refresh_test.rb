require "test_helper"

class FeedRefreshTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup { @feed = feeds(:news) }

  test "adds new entries only" do
    serve @feed.url => rss(item(guid: "a") + item(guid: "b"))
    assert_difference(-> { @feed.entries.count }, 2) { @feed.refresh }
    serve @feed.url => rss(item(guid: "a") + item(guid: "b") + item(guid: "c"))
    assert_difference(-> { @feed.entries.count }, 1) { @feed.refresh }
    assert_in_delta 30.minutes.from_now, @feed.next_fetch_at, 5
  end

  test "failures back off to once a day, and success recovers" do
    serve({})
    @feed.refresh
    assert_in_delta 30.minutes.from_now, @feed.next_fetch_at, 5
    @feed.refresh
    assert_in_delta 1.hour.from_now, @feed.next_fetch_at, 5
    10.times { @feed.refresh }
    assert_in_delta 1.day.from_now, @feed.next_fetch_at, 5
    assert_predicate @feed.last_error, :present?

    serve @feed.url => rss(item)
    @feed.refresh
    assert_nil @feed.last_error
    assert_equal 0, @feed.failure_count
  end

  test "a feed that turns into a web page is a failure and keeps its entries" do
    serve @feed.url => "<html>Parked</html>"
    assert_no_difference(-> { Entry.count }) { @feed.refresh }
    assert_equal 1, @feed.failure_count
  end

  test "only feeds that are due and followed are queued, once" do
    extra = Feed.create!(title: "Nobody", url: "https://nobody.example/rss")
    feeds(:blog).update!(next_fetch_at: 5.minutes.from_now)
    assert_enqueued_with(job: RefreshFeedJob, args: [ @feed ]) { RefreshDueFeedsJob.perform_now }
    assert_no_enqueued_jobs(only: RefreshFeedJob) { RefreshDueFeedsJob.perform_now }
    assert_includes Feed.where(next_fetch_at: ..Time.current), extra
  end

  test "old entries go, unless the feed still lists them, and don't come back" do
    serve @feed.url => rss(item(guid: "leaves") + item(guid: "stays"))
    @feed.refresh
    travel 91.days
    PurgeOldEntriesJob.perform_now
    assert_equal %w[leaves stays], guids, "nothing has replaced them yet"

    serve @feed.url => rss(item(guid: "stays") + item(guid: "new"))
    @feed.refresh
    PurgeOldEntriesJob.perform_now
    assert_equal %w[new stays], guids

    @feed.refresh
    assert_equal %w[new stays], guids
  end

  test "feeds nobody follows are deleted after a day" do
    subscriptions(:ana_news).destroy!
    @feed.update!(created_at: 2.days.ago)
    PurgeOldEntriesJob.perform_now
    assert_not Feed.exists?(@feed.id)
    assert Feed.exists?(feeds(:blog).id)
  end

  private
    def guids = @feed.entries.where.not(guid: "headline-1").pluck(:guid).sort
end
