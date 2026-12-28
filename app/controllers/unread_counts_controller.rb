class UnreadCountsController < ApplicationController
  def show
    render json: current_user.subscriptions.unread_counts
  end
end
