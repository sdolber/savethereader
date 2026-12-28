class RefreshFeedJob < ApplicationJob
  def perform(feed)
    feed.refresh
  end
end
