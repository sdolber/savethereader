require "test_helper"

class OrganizingTest < ActionDispatch::IntegrationTest
  setup do
    sign_in
    @tech = groups(:ana_tech)
    @news = subscriptions(:ana_news)
  end

  test "creating, renaming, ordering and deleting groups" do
    post groups_path, params: { name: "Music" }
    music = users(:ana).groups.find_by!(name: "Music")
    patch group_path(music), params: { name: "Songs" }
    assert_equal "Songs", music.reload.name
    patch group_path(music), params: { name: "tech" }
    assert_match "must be new", flash[:alert]

    patch reorder_groups_path, params: { ids: [ music.id, @tech.id, groups(:ben_tech).id ] }
    get subscriptions_path
    assert_equal [ music.id, @tech.id ].map(&:to_s), css_select("[data-group-id]").map { |g| g["data-group-id"] }
    assert_equal 0, groups(:ben_tech).reload.position

    delete group_path(@tech)
    assert_nil @news.reload.group_id
  end

  test "moving a feed" do
    patch subscription_path(@news), params: { group_id: "" }
    assert_nil @news.reload.group_id
    patch subscription_path(@news), params: { group_id: @tech.id }
    assert_equal @tech, @news.reload.group
  end

  test "other people's groups and feeds are out of reach" do
    patch subscription_path(@news), params: { group_id: groups(:ben_tech).id }
    assert_response :not_found
    patch subscription_path(subscriptions(:ben_blog)), params: { group_id: "" }
    assert_response :not_found
    patch group_path(groups(:ben_tech)), params: { name: "Mine" }
    assert_response :not_found
    delete group_path(groups(:ben_tech))
    assert_response :not_found
    get opml_path
    assert_no_match feeds(:blog).url, response.body
  end

  test "importing a file" do
    file = Rack::Test::UploadedFile.new(StringIO.new('<opml><body><outline title="N" xmlUrl="https://n.example/rss"/></body></opml>'), "text/xml", original_filename: "feeds.opml")
    post opml_path, params: { file: }
    assert_match "1 feed added", flash[:notice]
    post opml_path, params: { file: "text" }
    assert_match "Choose a file", flash[:alert]
  end
end
