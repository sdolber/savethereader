# A feed is shared by everyone subscribed to it, so it's fetched only once.
class Feed < ApplicationRecord
  REFRESH_INTERVAL = 30.minutes
  MAX_INTERVAL = 1.day # for feeds that keep failing

  URL_FORMAT = %r{\Ahttps?://[^\s/]+\S*\z}i
  MAX_URL = 2000

  has_many :entries, dependent: :delete_all
  has_many :subscriptions, dependent: :destroy

  validates :title, presence: true
  validates :url, presence: true, uniqueness: true, length: { maximum: MAX_URL },
    format: { with: URL_FORMAT, message: "must be a web address" }

  scope :due, -> { where(next_fetch_at: ..Time.current).where(id: Subscription.select(:feed_id)) }
  scope :abandoned, -> { where(created_at: ..1.day.ago).where.not(id: Subscription.select(:feed_id)) }

  # Finds the feed behind an address, reusing one we already have.
  def self.discover(input)
    known = find_by(url: FeedFinder.normalize(input)) and return known

    found = FeedFinder.find(input)
    feed = find_or_create_by!(url: found.response.url) { |f| f.title = found.document.title.truncate(255) }
    feed.store(found.response, found.document)
    feed
  end

  def refresh
    response = FeedFetcher.fetch(url, etag:, last_modified:)
    if response.not_modified?
      record_success
    else
      store(response)
    end
  rescue FeedFetcher::Error => e
    record_failure(e.message)
  rescue FeedDocument::NotAFeed
    record_failure("The address no longer has a feed")
  end

  def store(response, document = nil)
    digest = Digest::SHA256.hexdigest(response.body)
    if digest != content_digest
      document ||= FeedDocument.new(response)
      seen_at = Time.current
      transaction do
        add_entries(document.items, seen_at)
        update!(title: document.title.truncate(255), site_url: document.site_url, content_digest: digest, content_changed_at: seen_at)
      end
    end
    record_success(etag: response.etag, last_modified: response.last_modified)
  end

  private
    def add_entries(items, seen_at)
      known = entries.where(guid: items.map(&:guid))
      known_guids = known.pluck(:guid).to_set
      known.update_all(last_seen_at: seen_at)

      # Entries without a date get the time we first saw them, spaced out so they
      # keep the feed's order.
      rows = items.each_with_index.reject { |item, _| known_guids.include?(item.guid) }.map do |item, position|
        item.to_h.merge(published_at: item.published_at || seen_at - (position * 0.001), last_seen_at: seen_at)
      end
      entries.insert_all(rows, unique_by: %i[feed_id guid]) if rows.any?
    end

    def record_success(**attributes)
      update!(last_fetched_at: Time.current, next_fetch_at: REFRESH_INTERVAL.from_now, failure_count: 0, last_error: nil, **attributes)
    end

    def record_failure(message)
      wait = [ REFRESH_INTERVAL * 2**[ failure_count, 10 ].min, MAX_INTERVAL ].min
      update!(failure_count: failure_count + 1, last_error: message, next_fetch_at: wait.from_now)
    end
end
