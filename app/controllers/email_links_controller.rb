# Supabase's invite and reset emails send people to our Site URL with tokens in
# the URL fragment, which browsers don't send to the server. email_link_controller.js
# posts them here.
class EmailLinksController < ApplicationController
  allow_unauthenticated_access
  rate_limit to: 10, within: 3.minutes

  def create
    # Exchanging the token proves that it is genuine.
    start_session supabase_auth.refresh(params[:refresh_token].to_s)
    redirect_to edit_password_path
  rescue SupabaseAuth::Rejected
    redirect_to login_path, alert: "That link is invalid or has expired. Please ask for a new one."
  end
end
