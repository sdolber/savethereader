# "Mark all read", for one feed or everything.
class CatchUpsController < ApplicationController
  def create
    subscriptions = current_user.subscriptions
    subscriptions = subscriptions.where(id: subscriptions.find(params[:subscription_id]).id) if params[:subscription_id].present?
    subscriptions.catch_up [ Time.iso8601(params[:up_to].to_s), Time.current ].min

    redirect_back_or_to root_path, status: :see_other
  rescue ArgumentError
    head :bad_request
  end
end
