class PasswordsController < ApplicationController
  MESSAGES = {
    "weak_password" => "That password is too weak. Try a longer one.",
    "same_password" => "That's already your password. Choose a different one.",
    "reauthentication_needed" => "Please use “Forgot your password?” on the login page to change it."
  }.freeze

  def edit
  end

  def update
    if params[:password].to_s != params[:password_confirmation].to_s
      return reject("The passwords don't match.")
    end

    supabase_auth.update_password(access_token, params[:password].to_s)
    redirect_to root_path, notice: "Your password is saved."
  rescue SupabaseAuth::Rejected => e
    logger.warn "Password not changed: #{e.code || e.message}"
    reject MESSAGES.fetch(e.code, "Your password couldn't be changed. Please try again.")
  end

  private
    def reject(message)
      flash.now[:alert] = message
      render :edit, status: :unprocessable_entity
    end
end
