# Marks stories as read, several at a time as someone scrolls past them.
class EntryReadsController < ApplicationController
  def create
    ids = Array(params[:entry_ids]).first(200).map(&:to_i)
    rows = Entry.where(id: ids).followed_by(current_user.subscriptions).unread.pluck("subscriptions.id", "entries.id")
      .map { |subscription_id, entry_id| { subscription_id:, entry_id: } }
    EntryRead.insert_all(rows, unique_by: %i[subscription_id entry_id]) if rows.any?

    render json: current_user.subscriptions.unread_counts
  end
end
