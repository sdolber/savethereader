class PasswordResetsController < ApplicationController
  allow_unauthenticated_access
  rate_limit to: 5, within: 10.minutes, only: :create,
    with: -> { redirect_to new_password_reset_path, alert: "Too many attempts. Please try again later." }

  def new
  end

  def create
    begin
      supabase_auth.send_password_reset(params[:email].to_s.strip)
    rescue SupabaseAuth::Rejected => e
      logger.warn "Password reset not sent: #{e.code || e.message}"
    end
    # Same answer either way, so this can't be used to find out who has an account.
    redirect_to login_path, notice: "If that address has an account, a reset link is on its way."
  end
end
