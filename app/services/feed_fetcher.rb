# Downloads a URL that a user or a feed gave us, so nothing about it is trusted:
# private network addresses are refused (also after redirects), and time and size
# are limited.
class FeedFetcher
  class Error < StandardError; end

  Response = Data.define(:url, :body, :content_type, :charset, :etag, :last_modified, :not_modified) do
    alias_method :not_modified?, :not_modified
  end

  MAX_BYTES = 10.megabytes
  MAX_SECONDS = 15
  USER_AGENT = "SaveTheReader/2.0 (RSS reader)"
  ACCEPT = "application/atom+xml, application/rss+xml, application/feed+json, application/xml;q=0.9, text/html;q=0.8, */*;q=0.5"

  # Can be replaced in tests to reach a local server.
  class_attribute :client, default: SsrfFilter

  def self.fetch(...) = new.fetch(...)

  def fetch(url, etag: nil, last_modified: nil)
    headers = { "User-Agent" => USER_AGENT, "Accept" => ACCEPT, "If-None-Match" => etag, "If-Modified-Since" => last_modified }.compact
    body = nil

    response = Timeout.timeout(MAX_SECONDS) do
      client.get(url, headers:, max_redirects: 5, http_options: { open_timeout: 5, read_timeout: 10 }) do |res|
        body = read_limited(res) if res.is_a?(Net::HTTPSuccess)
      end
    end

    unless response.is_a?(Net::HTTPSuccess) || response.is_a?(Net::HTTPNotModified)
      raise Error, "The site answered with an error (#{response.code})"
    end

    Response.new(
      url: response.uri.to_s, body:, content_type: response.content_type.to_s.downcase, charset: response.type_params["charset"],
      etag: response["ETag"], last_modified: response["Last-Modified"], not_modified: response.is_a?(Net::HTTPNotModified)
    )
  rescue Timeout::Error
    raise Error, "The site took too long to answer"
  rescue SsrfFilter::TooManyRedirects
    raise Error, "The site redirected too many times"
  # Private addresses get the same message as unreachable ones, so this can't be
  # used to map our network.
  rescue SsrfFilter::Error, URI::Error, SocketError, SystemCallError, IOError, OpenSSL::SSL::SSLError,
    Net::ProtocolError, Net::HTTPBadResponse, Zlib::Error, Resolv::ResolvError, ArgumentError
    raise Error, "The site couldn't be reached"
  end

  private
    # Counts bytes after decompression.
    def read_limited(response)
      body = +"".b
      response.read_body do |chunk|
        body << chunk
        raise Error, "The feed is too large" if body.bytesize > MAX_BYTES
      end
      body
    end
end
