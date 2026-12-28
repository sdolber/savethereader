# Runs every few minutes and queues the feeds whose turn it is.
class RefreshDueFeedsJob < ApplicationJob
  def perform
    Feed.due.find_each do |feed|
      # Moves the feed out of the way of the next run. If its job is lost, it
      # simply comes up again.
      feed.update_columns(next_fetch_at: Feed::REFRESH_INTERVAL.from_now)
      RefreshFeedJob.perform_later(feed)
    end
  end
end
