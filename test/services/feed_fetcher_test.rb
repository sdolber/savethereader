require "test_helper"

class FeedFetcherTest < ActiveSupport::TestCase
  setup { WebMock.allow_net_connect! }
  teardown { WebMock.disable_net_connect! }

  test "refuses private addresses however they're written" do
    %w[
      http://127.0.0.1/ http://localhost/ http://[::1]/ http://10.0.0.5/ http://192.168.1.1/ http://169.254.169.254/latest/meta-data
      http://[fd12:3456::1]/ http://[::ffff:127.0.0.1]/ http://2130706433/ http://0x7f.1/ http://0/ file:///etc/passwd ftp://example.com/
    ].each do |url|
      error = assert_raises(FeedFetcher::Error, url) { FeedFetcher.fetch(url) }
      assert_equal "The site couldn't be reached", error.message
    end
  end

  test "follows redirects, and refuses ones that lead inside" do
    with_server do |base|
      assert_equal "#{base}/ok", FeedFetcher.fetch("#{base}/moved").url
      assert_raises(FeedFetcher::Error) { FeedFetcher.fetch("#{base}/inside") }
      assert_match "redirected too many", assert_raises(FeedFetcher::Error) { FeedFetcher.fetch("#{base}/loop") }.message
    end
  end

  test "limits the size, also of compressed answers" do
    with_server do |base|
      assert_match "too large", assert_raises(FeedFetcher::Error) { FeedFetcher.fetch("#{base}/bomb") }.message
    end
  end

  test "sends what it knows, so unchanged feeds aren't sent again" do
    with_server do |base|
      first = FeedFetcher.fetch("#{base}/ok")
      assert_equal "hello", first.body
      assert_predicate FeedFetcher.fetch("#{base}/ok", etag: first.etag), :not_modified?
      assert_match "404", assert_raises(FeedFetcher::Error) { FeedFetcher.fetch("#{base}/missing") }.message
    end
  end

  # A real server on localhost. The client stands in for DNS: only the name
  # "public.test" is treated as a public address.
  class LocalClient
    def self.get(url, options, &block)
      return SsrfFilter.get(url, options, &block) unless URI(url).host == "public.test"
      uri = URI(url)
      6.times do
        response = Net::HTTP.start(uri.host, uri.port, ipaddr: "127.0.0.1") do |http|
          http.request(Net::HTTP::Get.new(uri, options[:headers])) { |res| block.call(res) }
        end
        return response unless response["location"]
        uri = URI.join(uri, response["location"])
        return SsrfFilter.get(uri, options, &block) unless uri.host == "public.test"
      end
      raise SsrfFilter::TooManyRedirects
    end
  end

  private
    def with_server
      server = TCPServer.new("127.0.0.1", 0)
      thread = Thread.new { loop { serve(server.accept) } }
      FeedFetcher.client = LocalClient
      yield "http://public.test:#{server.addr[1]}"
    ensure
      FeedFetcher.client = SsrfFilter
      thread&.kill
      server&.close
    end

    def serve(socket)
      path = socket.gets.split[1]
      headers = +""
      while (line = socket.gets) && line != "\r\n" do headers << line end
      case path
      when "/moved" then respond(socket, "301 Moved", "Location: /ok")
      when "/loop" then respond(socket, "302 Found", "Location: /loop")
      when "/inside" then respond(socket, "302 Found", "Location: http://169.254.169.254/")
      when "/bomb" then respond(socket, "200 OK", "Content-Encoding: gzip", Zlib.gzip("0" * 12.megabytes))
      when "/ok" then headers.include?('"v1"') ? respond(socket, "304 Not Modified") : respond(socket, "200 OK", 'ETag: "v1"', "hello")
      else respond(socket, "404 Not Found")
      end
    rescue SystemCallError
      nil # the client hung up
    ensure
      socket.close
    end

    def respond(socket, status, header = "X-Test: 1", body = "")
      socket.write("HTTP/1.1 #{status}\r\n#{header}\r\nContent-Length: #{body.bytesize}\r\nConnection: close\r\n\r\n#{body}")
    end
end
