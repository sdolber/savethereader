require "test_helper"

class FeedFinderTest < ActiveSupport::TestCase
  test "tidies what people type" do
    assert_equal "https://example.com", FeedFinder.normalize(" example.com ")
    assert_equal "https://example.com/rss", FeedFinder.normalize("feed://example.com/rss")
    assert_equal "http://example.com/rss", FeedFinder.normalize("feed:http://example.com/rss#top")
  end

  test "finds the feed a page links to" do
    serve "https://site.example/blog" => '<link rel="alternate" type="application/rss+xml" href="../posts.xml">', "https://site.example/posts.xml" => rss(item)
    assert_equal "https://site.example/posts.xml", FeedFinder.find("site.example/blog").response.url
  end

  test "tries common addresses" do
    serve "https://site.example" => "<h1>No links</h1>", "https://site.example/rss.xml" => rss(item)
    assert_equal "https://site.example/rss.xml", FeedFinder.find("site.example").response.url
  end

  test "says when there's none" do
    serve "https://site.example" => "<h1>No feed</h1>"
    assert_raises(FeedFinder::NotFound) { FeedFinder.find("site.example") }
    assert_raises(FeedFinder::NotFound) { FeedFinder.find("nowhere.example") }
    assert_raises(FeedFinder::NotFound) { FeedFinder.find("not an address") }
  end
end
