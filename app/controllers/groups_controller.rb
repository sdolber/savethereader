class GroupsController < ApplicationController
  def create
    group = current_user.groups.new(name: params[:name], position: current_user.groups.maximum(:position).to_i + 1)
    finish group.save
  end

  def update
    group = current_user.groups.find(params[:id])
    finish group.update(name: params[:name])
  end

  def destroy
    current_user.groups.find(params[:id]).destroy!
    redirect_to subscriptions_path, status: :see_other
  end

  # The ids of all groups, in their new order.
  def reorder
    ids = Array(params[:ids]).map(&:to_i)
    Group.transaction do
      current_user.groups.each { |group| group.update!(position: ids.index(group.id) || ids.size) }
    end
    redirect_to subscriptions_path, status: :see_other
  end

  private
    def finish(saved)
      alert = "A group's name must be new and have 1 to 50 characters." unless saved
      redirect_to subscriptions_path, alert:, status: :see_other
    end
end
