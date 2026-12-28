require "test_helper"

class SubscriptionsTest < ActionDispatch::IntegrationTest
  test "adding a feed shows its stories" do
    sign_in
    serve "https://new.example/rss" => rss(item(title: "Fresh news", guid: "1"))
    assert_difference(-> { users(:ana).subscriptions.count }) do
      post subscriptions_path, params: { url: "new.example/rss", group_id: groups(:ana_tech).id }
    end
    follow_redirect!
    assert_select "article", /Fresh news/
    assert_equal groups(:ana_tech), users(:ana).subscriptions.last.group
  end

  test "a feed we already have is shared, and adding it twice is harmless" do
    sign_in
    assert_no_difference(-> { Feed.count }) do
      2.times { post subscriptions_path, params: { url: feeds(:blog).url } }
    end
    assert_equal 1, users(:ana).subscriptions.where(feed: feeds(:blog)).count
    assert_redirected_to subscription_stories_path(users(:ana).subscriptions.find_by(feed: feeds(:blog)))
    assert_match "already have", flash[:notice]
  end

  test "a feed we already have can be added through its site's address" do
    sign_in
    serve "https://blog.example.com" => '<link rel="alternate" type="application/rss+xml" href="/feed">', feeds(:blog).url => rss(item)
    assert_no_difference(-> { Feed.count }) { post subscriptions_path, params: { url: "blog.example.com" } }
    assert users(:ana).subscriptions.exists?(feed: feeds(:blog))
  end

  test "someone else's group is ignored" do
    sign_in
    post subscriptions_path, params: { url: feeds(:blog).url, group_id: groups(:ben_tech).id }
    assert_nil users(:ana).subscriptions.find_by(feed: feeds(:blog)).group
  end

  test "explains when there's no feed" do
    sign_in
    serve "https://plain.example" => "<h1>Hi</h1>"
    [ "plain.example", "", "http://127.0.0.1:6379/" ].each do |url|
      assert_no_difference(-> { Feed.count }) { post subscriptions_path, params: { url: } }
      assert_response :unprocessable_entity
      assert_select "[role=alert]"
    end
  end

  test "other people's subscriptions can't be seen or removed" do
    sign_in
    get subscription_stories_path(subscriptions(:ben_blog))
    assert_response :not_found
    delete subscription_path(subscriptions(:ben_blog))
    assert_response :not_found
    assert Subscription.exists?(subscriptions(:ben_blog).id)
  end

  test "removing a feed" do
    sign_in
    delete subscription_path(subscriptions(:ana_news))
    assert_redirected_to subscriptions_path
    assert Feed.exists?(feeds(:news).id)
  end
end
