# Signs people in with Supabase and keeps the result in our encrypted cookie.
# Every page requires a login unless it calls allow_unauthenticated_access.
module Authentication
  extend ActiveSupport::Concern

  REFRESH_MARGIN = 60 # seconds before the access token expires

  included do
    before_action :require_login
    helper_method :current_user
    rescue_from SupabaseAuth::Unavailable, with: :login_service_unavailable
  end

  class_methods do
    def allow_unauthenticated_access(**options)
      skip_before_action :require_login, **options
    end
  end

  private
    def current_user
      return @current_user if defined?(@current_user)
      @current_user = resume_session
    end

    def require_login
      redirect_to login_path unless current_user
    end

    # Renewing the token is also how someone removed in Supabase loses access.
    def resume_session
      auth = session[:auth] or return
      if auth["expires_at"].to_i <= Time.current.to_i + REFRESH_MARGIN
        renewed = supabase_auth.refresh(auth["refresh_token"])
        store_auth(renewed)
        auth = session[:auth]
      end
      User.find_by(id: auth["user_id"])
    rescue SupabaseAuth::RateLimited => e
      raise SupabaseAuth::Unavailable, e.message
    rescue SupabaseAuth::Rejected
      reset_session
      nil
    end

    def start_session(supabase_session)
      reset_session # prevents session fixation
      store_auth(supabase_session)
      @current_user = User.sync_from_supabase(supabase_session)
    end

    def store_auth(supabase_session)
      session[:auth] = supabase_session.to_h.slice(:user_id, :access_token, :refresh_token, :expires_at).stringify_keys
    end

    def access_token = session.dig(:auth, "access_token")

    def supabase_auth = @supabase_auth ||= SupabaseAuth.new

    def login_service_unavailable(error)
      logger.error "Supabase Auth unavailable: #{error.message}"
      render plain: "The login service isn't responding. Please try again in a moment.", status: :service_unavailable
    end
end
