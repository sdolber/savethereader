class OpmlController < ApplicationController
  rate_limit to: 10, within: 10.minutes, only: :create, by: -> { current_user&.id || request.remote_ip },
    with: -> { redirect_to subscriptions_path, alert: "Too many imports. Please wait a few minutes." }

  def show
    send_data Opml.export(current_user), filename: "savethereader-#{Date.current}.opml", type: "text/x-opml"
  end

  def create
    file = params[:file]
    raise Opml::Invalid, "Choose a file first" unless file.respond_to?(:read)
    raise Opml::Invalid, "That file is too large" if file.size > Opml::MAX_BYTES

    redirect_to subscriptions_path, notice: summary(Opml.import(current_user, file.read))
  rescue Opml::Invalid => e
    redirect_to subscriptions_path, alert: "#{e.message}."
  end

  private
    def summary(result)
      parts = [ "#{helpers.pluralize(result.added, "feed")} added." ]
      parts << "Their stories will appear in a few minutes." if result.added.positive?
      parts << "You already had #{result.already_there}." if result.already_there.positive?
      parts << "#{result.skipped} skipped (repeated or not usable)." if result.skipped.positive?
      parts.join(" ")
    end
end
