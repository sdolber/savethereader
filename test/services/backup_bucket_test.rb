require "test_helper"

class BackupBucketTest < ActiveSupport::TestCase
  ENVIRONMENT = { "BUCKET" => "box", "ENDPOINT" => "https://storage.example", "REGION" => "auto", "ACCESS_KEY_ID" => "id", "SECRET_ACCESS_KEY" => "secret" }.freeze

  test "writes signed requests" do
    put = stub_request(:put, "https://box.storage.example/savethereader-day-07.json.gz")
      .with(body: "data", headers: { "Authorization" => %r{\AAWS4-HMAC-SHA256 Credential=id/\d+/auto/s3/aws4_request} })
    BackupBucket.new(ENVIRONMENT).write(BackupBucket.key(7), "data")
    assert_requested put
  end

  test "can put the bucket's name in the path" do
    stub_request(:get, "https://storage.example/box/file").to_return(body: "data")
    assert_equal "data", BackupBucket.new(ENVIRONMENT.merge("BUCKET_URL_STYLE" => "path")).read("file")
  end

  test "reports failures" do
    stub_request(:get, /storage.example/).to_return(status: 403, body: "<Error><Code>AccessDenied</Code></Error>")
    error = assert_raises(BackupBucket::Error) { BackupBucket.new(ENVIRONMENT).check }
    assert_equal "the bucket answered with 403 AccessDenied", error.message
  end
end
