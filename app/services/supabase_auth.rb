require "net/http"

# Minimal client for the Supabase Auth REST API. Called only from the server,
# so Supabase tokens and keys never reach page JavaScript.
class SupabaseAuth
  class Error < StandardError
    attr_reader :code

    def initialize(message, code: nil)
      super(message)
      @code = code
    end
  end

  # Supabase refused the request: wrong password, expired token, weak password...
  class Rejected < Error; end
  class RateLimited < Rejected; end
  # Supabase could not be reached or failed. Says nothing about the user.
  class Unavailable < Error; end

  Session = Data.define(:user_id, :email, :access_token, :refresh_token, :expires_at)

  NETWORK_ERRORS = [ SocketError, SystemCallError, IOError, Timeout::Error, OpenSSL::SSL::SSLError, Net::ProtocolError ].freeze

  def initialize(url: ENV.fetch("SUPABASE_URL"), key: ENV.fetch("SUPABASE_PUBLISHABLE_KEY"))
    @base = "#{url.chomp("/")}/auth/v1"
    @key = key
  end

  def sign_in(email:, password:)
    build_session request(:post, "/token?grant_type=password", body: { email:, password: })
  end

  def refresh(refresh_token)
    build_session request(:post, "/token?grant_type=refresh_token", body: { refresh_token: })
  end

  # Without a redirect the emailed link goes to the project's Site URL.
  def send_password_reset(email)
    request(:post, "/recover", body: { email: })
  end

  def update_password(access_token, password)
    request(:put, "/user", body: { password: }, token: access_token)
  end

  def sign_out(access_token)
    request(:post, "/logout?scope=local", token: access_token)
  end

  private
    def request(method, path, body: nil, token: nil)
      uri = URI(@base + path)
      req = Net::HTTP.const_get(method.to_s.capitalize).new(uri)
      req["apikey"] = @key
      req["Authorization"] = "Bearer #{token}" if token
      req["Content-Type"] = "application/json"
      req.body = (body || {}).to_json

      response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https", open_timeout: 5, read_timeout: 10) do |http|
        http.request(req)
      end
      parse(response)
    rescue *NETWORK_ERRORS => e
      raise Unavailable, "#{e.class}: #{e.message}"
    end

    def parse(response)
      data = response.body.present? ? JSON.parse(response.body) : {}
      return data if response.is_a?(Net::HTTPSuccess)

      message = data["msg"] || data["message"] || "HTTP #{response.code}"
      code = data["error_code"]
      case response.code.to_i
      when 429 then raise RateLimited.new(message, code:)
      # A bad API key is our misconfiguration, not a reason to sign users out.
      when 401 then raise (code ? Rejected : Unavailable).new(message, code:)
      when 400..499 then raise Rejected.new(message, code:)
      else raise Unavailable.new(message, code:)
      end
    rescue JSON::ParserError
      raise Unavailable, "Unreadable response (HTTP #{response.code})"
    end

    def build_session(data)
      Session.new(
        user_id: data.fetch("user").fetch("id"),
        email: data.fetch("user").fetch("email"),
        access_token: data.fetch("access_token"),
        refresh_token: data.fetch("refresh_token"),
        expires_at: Time.current.to_i + data.fetch("expires_in").to_i
      )
    end
end
