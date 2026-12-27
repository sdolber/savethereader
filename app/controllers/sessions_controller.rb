class SessionsController < ApplicationController
  allow_unauthenticated_access
  rate_limit to: 10, within: 3.minutes, only: :create,
    with: -> { redirect_to login_path, alert: "Too many attempts. Please wait a few minutes." }

  def new
    redirect_to root_path if current_user
  end

  def create
    start_session supabase_auth.sign_in(email: params[:email].to_s.strip, password: params[:password].to_s)
    redirect_to root_path
  rescue SupabaseAuth::RateLimited
    redirect_to login_path, alert: "Too many attempts. Please wait a few minutes."
  rescue SupabaseAuth::Rejected
    flash.now[:alert] = "That email and password don't match."
    render :new, status: :unprocessable_entity
  end

  def destroy
    begin
      supabase_auth.sign_out(access_token) if access_token
    rescue SupabaseAuth::Error => e
      logger.warn "Supabase sign out failed: #{e.message}" # still sign out here
    end
    reset_session
    redirect_to login_path, notice: "You're signed out.", status: :see_other
  end
end
