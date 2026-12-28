require "test_helper"

class StoriesTest < ActionDispatch::IntegrationTest
  setup { sign_in }

  test "shows unread stories of your feeds only" do
    get root_path
    assert_select "article", 1
    assert_select "article h2", /A headline/
    assert_select "nav [data-key=all]", "1"
    assert_select "nav", { text: /Small Blog/, count: 0 }
  end

  test "marking stories read, and showing them again" do
    post entry_reads_path, params: { entry_ids: [ entries(:headline).id ] }
    assert_equal({}, response.parsed_body)
    get root_path
    assert_select "article", 0
    assert_select "main", /all caught up/

    get root_path(show_read: 1)
    assert_select "article[data-read]", 1
    get subscription_stories_path(subscriptions(:ana_news))
    assert_select "article[data-read]", 1, "the choice is remembered"
  end

  test "can't touch other people's feeds" do
    assert_no_difference(-> { EntryRead.count }) { post entry_reads_path, params: { entry_ids: [ entries(:post).id, "x", 0 ] } }
    get subscription_stories_path(subscriptions(:ben_blog))
    assert_response :not_found
    post catch_up_path, params: { subscription_id: subscriptions(:ben_blog).id, up_to: Time.current.iso8601 }
    assert_response :not_found
    post catch_up_path, params: { up_to: Time.current.iso8601 }
    assert_nil subscriptions(:ben_blog).reload.caught_up_at
  end

  test "mark all read" do
    get root_path
    up_to = css_select("input[name=up_to]").first["value"]
    late = feeds(:news).entries.create!(guid: "late", title: "Just in", published_at: Time.current)
    post catch_up_path, params: { up_to: }
    get root_path
    assert_select "article", 1
    assert_select "article[data-id='#{late.id}']"

    post catch_up_path, params: { up_to: "nonsense" }
    assert_response :bad_request
  end

  test "more stories load page by page" do
    30.times { |i| feeds(:news).entries.create!(guid: "n#{i}", title: "N#{i}", published_at: i.hours.ago) }
    get root_path
    assert_select "article", 20
    get css_select("turbo-frame[loading=lazy]").first["src"]
    assert_select "article", 11
    assert_select "nav", 0
    get root_path(after: "nonsense")
    assert_response :bad_request
  end

  test "unsafe content is cleaned even if it got stored" do
    entries(:headline).update!(content: '<p class="fixed" onclick="x()">Hi</p><script>alert(1)</script>')
    get root_path
    assert_select "article p[onclick], article p.fixed, article script", 0
  end
end
