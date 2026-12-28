class SubscriptionsController < ApplicationController
  rate_limit to: 30, within: 10.minutes, only: :create, by: -> { current_user&.id || request.remote_ip },
    with: -> { redirect_to new_subscription_path, alert: "That's a lot of feeds at once. Please wait a few minutes." }

  before_action :set_subscription, only: %i[show destroy]

  def new
    @groups = current_user.groups.order(:name)
  end

  def create
    group = current_user.groups.find_by(id: params[:group_id])
    subscription = current_user.subscriptions.create_or_find_by!(feed: Feed.discover(params[:url])) { |s| s.group = group }
    redirect_to subscription, notice: subscription.previously_new_record? ? "Feed added." : "You already have this feed."
  rescue ActiveRecord::RecordInvalid, FeedFinder::NotFound => e
    @groups = current_user.groups.order(:name)
    flash.now[:alert] = e.is_a?(FeedFinder::NotFound) ? "#{e.message}." : "That address can't be used."
    render :new, status: :unprocessable_entity
  end

  def show
    @entries = @subscription.feed.entries.order(created_at: :desc, id: :desc).limit(50).select(:id, :title, :url, :published_at, :created_at)
      .sort_by { |entry| entry.published_at || entry.created_at }.reverse
  end

  def destroy
    @subscription.destroy!
    redirect_to root_path, notice: "Feed removed.", status: :see_other
  end

  private
    def set_subscription
      @subscription = current_user.subscriptions.find(params[:id])
    end
end
