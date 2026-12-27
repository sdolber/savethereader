require "test_helper"

class SupabaseAuthTest < ActiveSupport::TestCase
  setup { @auth = SupabaseAuth.new }

  test "sends the api key and returns a session" do
    request = stub_request(:post, "#{SUPABASE}/token?grant_type=password")
      .with(headers: { "apikey" => "test-key" }, body: { email: "ana@example.com", password: "pw" }.to_json)
      .to_return(body: supabase_session.to_json)

    session = @auth.sign_in(email: "ana@example.com", password: "pw")

    assert_requested request
    assert_equal users(:ana).id, session.user_id
    assert_in_delta 1.hour.from_now.to_i, session.expires_at, 5
  end

  test "tells refusals from outages" do
    {
      [ 400, { error_code: "invalid_credentials" } ] => SupabaseAuth::Rejected,
      [ 429, { error_code: "over_request_rate_limit" } ] => SupabaseAuth::RateLimited,
      [ 401, { message: "Invalid API key" } ] => SupabaseAuth::Unavailable,
      [ 500, {} ] => SupabaseAuth::Unavailable
    }.each do |(status, body), error|
      stub_supabase(:post, "/token?grant_type=refresh_token", status:, body:)
      assert_equal error, assert_raises(SupabaseAuth::Error) { @auth.refresh("x") }.class
    end
  end

  test "network failures and non-JSON answers are outages" do
    stub_request(:post, /refresh_token/).to_timeout
    assert_raises(SupabaseAuth::Unavailable) { @auth.refresh("x") }
    stub_request(:post, /refresh_token/).to_return(status: 502, body: "<html>")
    assert_raises(SupabaseAuth::Unavailable) { @auth.refresh("x") }
  end
end
