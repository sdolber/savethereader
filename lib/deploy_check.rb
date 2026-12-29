# Runs before each deploy, so that a wrong setting stops it with an explanation
# while the previous version keeps running. Never prints a setting's value.
class DeployCheck
  REQUIRED = %w[DATABASE_URL REDIS_URL SUPABASE_URL SUPABASE_PUBLISHABLE_KEY].freeze

  attr_reader :errors, :warnings

  def initialize(env = ENV)
    @env = env
    @errors = []
    @warnings = []
  end

  def run
    missing = REQUIRED.select { |name| @env[name].blank? }
    missing.each { |name| errors << "#{name} isn't set." }

    check_database unless missing.include?("DATABASE_URL")
    check_redis unless missing.include?("REDIS_URL")
    check_supabase if (missing & %w[SUPABASE_URL SUPABASE_PUBLISHABLE_KEY]).empty?
    check_backups
    self
  end

  private
    def check_database
      uri = URI(@env["DATABASE_URL"])
      if uri.port == 6543
        errors << "DATABASE_URL is Supabase's transaction pooler (port 6543). Use the session pooler (port 5432)."
        return
      end
      ActiveRecord::Base.connection.select_value("SELECT 1")
    rescue URI::Error
      errors << "DATABASE_URL isn't a valid address. If the password has special characters, reset it to one with only letters and numbers."
    rescue ActiveRecord::ActiveRecordError => e
      hint = " Use the session pooler: the direct connection needs IPv6." if uri.host.to_s.match?(/\Adb\..+\.supabase\.co\z/)
      errors << "The database refused the connection (#{e.class.name.demodulize}). Check the password in DATABASE_URL.#{hint}"
    end

    def check_redis
      redis = RedisClient.new(url: @env["REDIS_URL"], timeout: 5)
      redis.call("PING")
    rescue RedisClient::Error, ArgumentError, URI::Error => e
      errors << "Redis can't be reached (#{e.class.name.demodulize}). Check REDIS_URL."
    ensure
      redis&.close
    end

    def check_supabase
      if @env["SUPABASE_PUBLISHABLE_KEY"].start_with?("sb_secret_")
        errors << "SUPABASE_PUBLISHABLE_KEY is a secret key. Use the publishable one."
        return
      end

      uri = URI("#{@env["SUPABASE_URL"].chomp("/")}/auth/v1/settings")
      raise ArgumentError, "not a web address" unless uri.is_a?(URI::HTTP) && uri.host.present?

      response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https", open_timeout: 5, read_timeout: 10) do |http|
        http.get(uri.request_uri, "apikey" => @env["SUPABASE_PUBLISHABLE_KEY"])
      end

      case response.code.to_i
      when 200
        unless JSON.parse(response.body)["disable_signup"]
          warnings << "Anyone can sign up. In Supabase, turn off \"Allow new users to sign up\"."
        end
      when 401, 403 then errors << "Supabase refused SUPABASE_PUBLISHABLE_KEY."
      when 404 then errors << "SUPABASE_URL isn't right. It looks like https://<project>.supabase.co, with nothing after it."
      else warnings << "Supabase answered with HTTP #{response.code}, so logins may not work."
      end
    rescue URI::Error, ArgumentError
      errors << "SUPABASE_URL isn't a valid address. It looks like https://<project>.supabase.co."
    rescue JSON::ParserError, *SupabaseAuth::NETWORK_ERRORS => e
      warnings << "Supabase can't be reached (#{e.class}). Check SUPABASE_URL if logins don't work."
    end

    # Problems with backups shouldn't keep a fix from going out.
    def check_backups
      return warnings << "There are no backups. See \"Backups\" in the README." unless BackupBucket.configured?
      BackupBucket.new.check
    rescue BackupBucket::Error, URI::Error, ArgumentError => e
      warnings << "Backups won't work: #{e.message}."
    end
end
