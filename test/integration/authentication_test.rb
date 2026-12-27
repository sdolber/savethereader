require "test_helper"

class AuthenticationTest < ActionDispatch::IntegrationTest
  test "pages need a login" do
    [ root_path, edit_password_path ].each do |path|
      get path
      assert_redirected_to login_path
    end
  end

  test "signing in shows only your own feeds" do
    sign_in
    follow_redirect!
    assert_response :success
    assert_select "nav", /Daily News/
    assert_select "nav", { text: /Small Blog/, count: 0 }
  end

  test "first sign in creates the user, later ones update the email" do
    newcomer = User.new(id: SecureRandom.uuid, email: "new@example.com")
    assert_difference(-> { User.count }) { sign_in newcomer }
    newcomer.email = "renamed@example.com"
    assert_no_difference(-> { User.count }) { sign_in newcomer }
    assert_equal "renamed@example.com", User.find(newcomer.id).email
  end

  test "wrong password" do
    stub_supabase(:post, "/token?grant_type=password", status: 400, body: { error_code: "invalid_credentials" })
    post login_path, params: { email: "ana@example.com", password: "nope" }
    assert_response :unprocessable_entity
    assert_select "[role=alert]", /don't match/
    get root_path
    assert_redirected_to login_path
  end

  test "an expiring session is renewed" do
    sign_in
    renew = stub_supabase(:post, "/token?grant_type=refresh_token", body: supabase_session(refresh_token: "refresh-2"))
    travel 2.hours do
      get root_path
      assert_response :success
      get root_path
    end
    assert_requested renew, times: 1
  end

  test "a revoked user is signed out when the session is renewed" do
    sign_in
    stub_supabase(:post, "/token?grant_type=refresh_token", status: 400, body: { error_code: "refresh_token_not_found" })
    travel 2.hours do
      get root_path
      assert_redirected_to login_path
    end
  end

  test "an outage doesn't sign anyone out" do
    sign_in
    stub_supabase(:post, "/token?grant_type=refresh_token", status: 503)
    travel 2.hours do
      get root_path
      assert_response :service_unavailable
      stub_supabase(:post, "/token?grant_type=refresh_token", body: supabase_session)
      get root_path
      assert_response :success
    end
  end

  test "signing out works even if Supabase is down" do
    sign_in
    stub_supabase(:post, "/logout?scope=local", status: 500)
    delete logout_path
    get root_path
    assert_redirected_to login_path
  end

  test "an emailed link signs in and asks for a password" do
    stub_supabase(:post, "/token?grant_type=refresh_token", body: supabase_session)
    post email_link_path, params: { refresh_token: "from-email" }
    assert_redirected_to edit_password_path

    change = stub_supabase(:put, "/user")
    patch password_path, params: { password: "a-new-password", password_confirmation: "different" }
    assert_response :unprocessable_entity
    assert_not_requested change

    patch password_path, params: { password: "a-new-password", password_confirmation: "a-new-password" }
    assert_redirected_to root_path
    assert_requested change
  end

  test "an expired emailed link" do
    stub_supabase(:post, "/token?grant_type=refresh_token", status: 400, body: { error_code: "validation_failed" })
    post email_link_path, params: { refresh_token: "" }
    assert_redirected_to login_path
  end

  test "password reset doesn't reveal who has an account" do
    stub_supabase(:post, "/recover")
    post password_reset_path, params: { email: "ana@example.com" }
    known = flash[:notice]
    stub_supabase(:post, "/recover", status: 422, body: { error_code: "email_address_invalid" })
    post password_reset_path, params: { email: "nobody@example.com" }
    assert_equal known, flash[:notice]
  end
end
