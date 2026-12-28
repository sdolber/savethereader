require "test_helper"

class OpmlTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup { @ben = users(:ben) }

  test "imports groups and feeds, and leaves the fetching to the worker" do
    result = nil
    assert_enqueued_with(job: RefreshDueFeedsJob) do
      result = Opml.import(@ben, opml(<<~XML))
        <outline title="TECH"><outline text="One" xmlUrl="https://one.example/rss" htmlUrl="https://one.example"/></outline>
        <outline text="Music"><outline text="Deep"><outline title="Two" xmlUrl="feed://two.example/rss"/></outline></outline>
        <outline title="Shared" xmlUrl="#{feeds(:news).url}"/>
        <outline title="Mine already" xmlUrl="#{feeds(:blog).url}"/>
        <outline title="Again" xmlUrl="https://one.example/rss"/>
        <outline title="Bad" xmlUrl="https://"/>
      XML
    end
    assert_equal [ 3, 1, 2 ], result.deconstruct_keys(nil).values_at(:added, :already_there, :skipped)

    by_url = @ben.subscriptions.includes(:feed, :group).to_h { |s| [ s.feed.url, s.group&.name ] }
    assert_equal({ "https://one.example/rss" => "Tech", "https://two.example/rss" => "Deep", feeds(:news).url => nil, feeds(:blog).url => nil }, by_url)
    assert_equal "Daily News", feeds(:news).reload.title, "a shared feed keeps its title"
    assert_includes Feed.due.pluck(:url), "https://one.example/rss"
    assert_in_delta 1.week.ago, @ben.subscriptions.find_by!(feed: feeds(:news)).caught_up_at, 5
  end

  test "refuses files without feeds" do
    [ "", "hello", "<html><body/></html>", opml("<outline text='Empty'/>"), opml("<outline xmlUrl='https://'/>"), "\x00\xFF".b ].each do |file|
      assert_raises(Opml::Invalid, file.inspect) { Opml.import(@ben, file) }
    end
  end

  test "doesn't read files from the server" do
    xml = %(<?xml version="1.0"?><!DOCTYPE o [<!ENTITY x SYSTEM "file:///etc/passwd">]><opml><body><outline title="&x;" text="ok" xmlUrl="https://x.example/rss"/></body></opml>)
    Opml.import(@ben, xml)
    assert_no_match(/root/, Feed.find_by!(url: "https://x.example/rss").title)
  end

  test "what's exported can be imported" do
    feeds(:news).update!(title: %(News & <b>"more"</b>))
    xml = Opml.export(users(:ana))
    @ben.subscriptions.destroy_all
    @ben.groups.destroy_all
    Opml.import(@ben, xml)
    assert_equal [ [ feeds(:news).url, "Tech" ] ], @ben.reload.subscriptions.map { |s| [ s.feed.url, s.group.name ] }
    assert_includes xml, "News &amp; &lt;b&gt;"
  end

  private
    def opml(body) = %(<?xml version="1.0" encoding="UTF-8"?><opml version="1.0"><head/><body>#{body}</body></opml>)
end
