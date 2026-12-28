# One page of stories, newest first. The cursor points at the last story shown
# rather than counting, so stories that arrive or are read meanwhile don't make
# the next page skip or repeat any.
class StoryPage
  SIZE = 20

  def initialize(subscriptions, show_read:, after: nil)
    @entries = Entry.followed_by(subscriptions).with_read_state.includes(:feed).order(published_at: :desc, id: :desc)
    @entries = @entries.unread unless show_read
    @entries = after_cursor(after) if after.present?
  end

  def stories = loaded.first(SIZE)

  def next_cursor
    return if loaded.size <= SIZE
    "#{stories.last.published_at.utc.iso8601(6)}_#{stories.last.id}"
  end

  private
    def loaded = @loaded ||= @entries.limit(SIZE + 1).to_a

    def after_cursor(cursor)
      time, id = cursor.split("_")
      @entries.where("(entries.published_at, entries.id) < (?, ?)", Time.iso8601(time), Integer(id, 10))
    rescue ArgumentError, TypeError
      raise ActionController::BadRequest, "Invalid cursor"
    end
end
