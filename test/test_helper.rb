ENV["RAILS_ENV"] ||= "test"
ENV["SUPABASE_URL"] = "https://test.supabase.co"
ENV["SUPABASE_PUBLISHABLE_KEY"] = "test-key"
require_relative "../config/environment"
require "rails/test_help"
require "webmock/minitest"
require_relative "feed_helpers"

module ActiveSupport
  class TestCase
    include FeedHelpers

    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    SUPABASE = "https://test.supabase.co/auth/v1"

    def supabase_session(user = users(:ana), **overrides)
      { access_token: "access-1", refresh_token: "refresh-1", expires_in: 3600,
        user: { id: user.id, email: user.email } }.merge(overrides)
    end

    def stub_supabase(method, path, status: 200, body: {})
      stub_request(method, "#{SUPABASE}#{path}").to_return(status:, body: body.to_json)
    end

    def sign_in(user = users(:ana), **overrides)
      stub_supabase(:post, "/token?grant_type=password", body: supabase_session(user, **overrides))
      post login_path, params: { email: user.email, password: "secret-password" }
    end
  end
end
