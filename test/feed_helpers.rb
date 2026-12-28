module FeedHelpers
  # Stands in for the web: answers the given addresses and nothing else.
  def serve(pages)
    client = Object.new
    client.define_singleton_method(:get) do |url, _options = {}, &block|
      body = pages[url.to_s] or raise SsrfFilter::UnresolvedHostname
      response = Net::HTTPOK.new("1.1", "200", "OK")
      response.uri = URI(url)
      response.define_singleton_method(:read_body) { |&chunk| chunk.call(body) }
      response.tap { block.call(response) }
    end
    FeedFetcher.client = client
  end

  def after_teardown
    FeedFetcher.client = SsrfFilter
    super
  end

  def feed_response(body, url: "https://site.example/feed", charset: nil)
    FeedFetcher::Response.new(url:, body:, content_type: "text/xml", charset:, etag: nil, last_modified: nil, not_modified: false)
  end

  def rss(items)
    %(<?xml version="1.0" encoding="UTF-8"?><rss version="2.0" xmlns:content="http://purl.org/rss/1.0/modules/content/"><channel><title>Test Feed</title><link>https://site.example/</link>#{items}</channel></rss>)
  end

  def item(title: "A story", link: "https://site.example/a", guid: "g", content: "<p>Text</p>", date: nil)
    "<item><title>#{title}</title><link>#{link}</link><guid isPermaLink=\"false\">#{guid}</guid><content:encoded>#{ERB::Util.h(content)}</content:encoded>#{"<pubDate>#{date}</pubDate>" if date}</item>"
  end
end
