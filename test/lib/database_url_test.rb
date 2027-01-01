require "test_helper"

class DatabaseUrlTest < ActiveSupport::TestCase
  test "stops with an explanation that doesn't show the password" do
    [ "[s3cret]", "s3#cret", "s3/cret", "s3?cret", "s3@cret", "s3%cret", "s3cret " ].each do |password|
      _, output = capture_io do
        assert_raises(SystemExit, password) { DatabaseUrl.check!("postgresql://postgres.abc:#{password}@pooler.example:5432/postgres") }
      end
      assert_match "DATABASE_URL isn't a valid address", output
      assert_no_match(/s3.?cret/, output)
    end
  end

  test "accepts plain and encoded passwords, and no address at all" do
    [ nil, "", "postgresql://postgres.abc:s3cret@pooler.example:5432/postgres", "postgres://u:s3%40cret@pooler.example/postgres", "postgres://localhost" ].each do |url|
      assert_nothing_raised { DatabaseUrl.check!(url) }
    end
  end
end
