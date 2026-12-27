class HomeController < ApplicationController
  def show
    @groups = current_user.groups.includes(subscriptions: :feed).order(:position, :name)
    @ungrouped = current_user.subscriptions.where(group: nil).includes(:feed)
  end
end
