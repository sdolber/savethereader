class StoriesController < ApplicationController
  def index
    # Remembered, so the choice also holds for the next feed.
    session[:show_read] = params[:show_read] == "1" if params.key?(:show_read)
    @show_read = session[:show_read] || false

    subscriptions = current_user.subscriptions
    if params[:subscription_id]
      @subscription = subscriptions.find(params[:subscription_id])
      subscriptions = subscriptions.where(id: @subscription.id)
    end

    @page = StoryPage.new(subscriptions, show_read: @show_read, after: params[:after])
    if params[:after]
      render partial: "page", locals: { page: @page, cursor: params[:after] }
    else
      # "Mark all read" covers what exists now, not what arrives while reading.
      @up_to = Entry.followed_by(subscriptions).maximum(:created_at)
    end
  end
end
