class SubscriptionsController < ApplicationController
  rate_limit to: 30, within: 10.minutes, only: :create, by: -> { current_user&.id || request.remote_ip },
    with: -> { redirect_to new_subscription_path, alert: "That's a lot of feeds at once. Please wait a few minutes." }

  def index
  end

  def new
    @groups = current_user.groups.order(:name)
  end

  def create
    group = current_user.groups.find_by(id: params[:group_id])
    subscription = current_user.subscriptions.find_or_create_by!(feed: Feed.discover(params[:url])) { |s| s.group = group }
    redirect_to subscription_stories_path(subscription), notice: subscription.previously_new_record? ? "Feed added." : "You already have this feed."
  rescue ActiveRecord::RecordInvalid, FeedFinder::NotFound => e
    @groups = current_user.groups.order(:name)
    flash.now[:alert] = e.is_a?(FeedFinder::NotFound) ? "#{e.message}." : "That address can't be used."
    render :new, status: :unprocessable_entity
  end

  # Moves a feed to another group, or to none.
  def update
    group = current_user.groups.find(params[:group_id]) if params[:group_id].present?
    current_user.subscriptions.find(params[:id]).update!(group:)
    redirect_to subscriptions_path, status: :see_other
  end

  def destroy
    current_user.subscriptions.find(params[:id]).destroy!
    redirect_to subscriptions_path, notice: "Feed removed.", status: :see_other
  end
end
