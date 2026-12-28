require "test_helper"

class FeedDocumentTest < ActiveSupport::TestCase
  test "reads the basics" do
    feed = parse rss(item(title: "Hello &amp;amp; &lt;b&gt;bye&lt;/b&gt;", link: "/one", guid: "g1"))
    assert_equal "Test Feed", feed.title
    assert_equal "https://site.example/", feed.site_url
    entry = feed.items.sole
    assert_equal [ "g1", "Hello & bye", "https://site.example/one" ], [ entry.guid, entry.title, entry.url ]
  end

  test "removes everything that could run or restyle the page" do
    html = <<~HTML
      <p class="fixed inset-0" id="x" style="color:red" onclick="a()" data-controller="email-link">Hi</p>
      <script>alert(1)</script><style>p{}</style><iframe src="https://evil.example"></iframe><form action="/logout"><input></form>
      <a href="javascript:alert(1)">bad</a> <a href=" java&#10;script:alert(1)">bad</a> <a href="/page">good</a>
      <img src="http://site.example/a.png" onerror="alert(1)"><img src="data:text/html,x"><svg onload="alert(1)"></svg>
    HTML
    content = parse(rss(item(content: html))).items.sole.content
    doc = Nokogiri::HTML5.fragment(content)

    assert_empty doc.css("script, style, iframe, form, input, svg")
    assert_empty doc.xpath(".//@*[starts-with(name(), 'on') or name()='class' or name()='id' or name()='style' or starts-with(name(), 'data-')]")
    assert_no_match(/javascript|script:/i, content)
    assert_equal [ "https://site.example/page" ], doc.css("a[href]").map { |a| a["href"] }
    assert_equal [ "https://site.example/a.png" ], doc.css("img[src]").map { |i| i["src"] }
    assert_equal "nofollow noopener noreferrer", doc.at("a")["rel"]
  end

  test "titles and links can't carry scripts" do
    entry = parse(rss(item(title: "&lt;script&gt;alert(1)&lt;/script&gt;News", link: "javascript:alert(1)", guid: "g"))).items.sole
    assert_nil entry.url
    assert_no_match(/</, entry.title)
  end

  test "copes with missing fields" do
    entry = parse(rss("<item><description>Only some text here</description></item>")).items.sole
    assert_equal "Only some text here", entry.title
    assert entry.guid.present?
    assert_nil entry.published_at
  end

  test "one hostile item doesn't spoil the feed" do
    deep = "<div>" * 5000
    feed = parse(rss(item(guid: "deep", content: deep) + item(guid: "fine", content: "ok")))
    assert_equal %w[deep fine], feed.items.map(&:guid)
  end

  test "dates in the future become now, and the newest items win" do
    many = (1..250).map { |i| item(guid: "g#{i}", date: (Time.current - i.hours).rfc2822) }.reverse.join
    items = parse(rss(many + item(guid: "future", date: 5.years.from_now.rfc2822))).items
    assert_equal FeedDocument::MAX_ITEMS, items.size
    assert_equal %w[future g1], items.first(2).map(&:guid)
    assert_operator items.first.published_at, :<=, Time.current
  end

  test "understands other encodings" do
    xml = rss(item(title: "Año nuevo")).sub("UTF-8", "ISO-8859-1").encode("ISO-8859-1")
    assert_equal "Año nuevo", parse(xml).items.sole.title
    assert_equal "Año nuevo", parse(rss(item(title: "Año nuevo")).sub(/<\?xml.*?\?>/, "").encode("ISO-8859-1"), charset: "ISO-8859-1").items.sole.title
    assert_equal "a b", parse(rss(item(title: "a\u0000 b"))).items.sole.title
  end

  test "reads atom with inline xhtml, and json feeds" do
    atom = <<~XML
      <?xml version="1.0" encoding="UTF-8"?><feed xmlns="http://www.w3.org/2005/Atom"><title>Atom</title><link href="https://site.example/"/>
      <entry><id>a1</id><title>One</title><link rel="alternate" type="text/html" href="https://site.example/1"/>
      <content type="xhtml"><div xmlns="http://www.w3.org/1999/xhtml"><p>Rich <em>text</em></p></div></content></entry></feed>
    XML
    assert_match "<em>text</em>", parse(atom).items.sole.content

    json = { version: "https://jsonfeed.org/version/1.1", title: "J", home_page_url: "https://site.example/", items: [ { id: "1", url: "https://site.example/1", title: "One", content_html: "<p>x</p>" } ] }.to_json
    assert_equal "One", parse(json).items.sole.title
  end

  test "other documents aren't feeds" do
    [ "<html><body>Hi</body></html>", "", "{}", "\xFF\xFE".b, "[1]" ].each do |body|
      assert_raises(FeedDocument::NotAFeed, body.inspect) { parse(body) }
    end
  end

  private
    def parse(body, charset: nil)
      FeedDocument.new(feed_response(body, charset:))
    end
end
