require "test_helper"

class DeployCheckTest < ActiveSupport::TestCase
  GOOD = {
    "DATABASE_URL" => "postgres://u:p@pooler.example:5432/postgres", "REDIS_URL" => "redis://127.0.0.1:1",
    "SUPABASE_URL" => "https://test.supabase.co", "SUPABASE_PUBLISHABLE_KEY" => "test-key"
  }.freeze

  setup { stub_supabase(:get, "/settings", body: { disable_signup: true }) }

  test "names what's missing" do
    assert_equal DeployCheck::REQUIRED.map { |name| "#{name} isn't set." }, DeployCheck.new({}).run.errors
  end

  test "only Redis is out of reach here" do
    errors = check.errors
    assert_equal 1, errors.size
    assert_match "Redis can't be reached", errors.first
  end

  test "explains common mistakes without showing the values" do
    {
      { "DATABASE_URL" => "postgres://u:s3cret@pooler.example:6543/postgres" } => "transaction pooler",
      { "DATABASE_URL" => "postgres://u:s3cret^[@pooler.example:5432/postgres" } => "special characters",
      { "SUPABASE_PUBLISHABLE_KEY" => "sb_secret_s3cret" } => "is a secret key",
      { "SUPABASE_URL" => "test.supabase.co" } => "SUPABASE_URL isn't"
    }.each do |change, message|
      errors = check(change).errors.join(" ")
      assert_match message, errors
      assert_no_match "s3cret", errors
    end
  end

  test "a refused key stops the deploy, an outage doesn't" do
    stub_supabase(:get, "/settings", status: 401)
    assert_match "refused SUPABASE_PUBLISHABLE_KEY", check.errors.join

    stub_request(:get, "#{SUPABASE}/settings").to_timeout
    assert_equal 1, check.errors.size
    assert_match "Supabase can't be reached", check.warnings.join
  end

  test "warns when anyone can sign up, and when there are no backups" do
    stub_supabase(:get, "/settings", body: { disable_signup: false })
    warnings = check.warnings.join
    assert_match "Anyone can sign up", warnings
    assert_match "no backups", warnings
  end

  private
    def check(change = {}) = DeployCheck.new(GOOD.merge(change)).run
end
