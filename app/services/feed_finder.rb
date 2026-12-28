# Turns what someone types ("example.com", a page or a feed address) into a feed.
class FeedFinder
  class NotFound < StandardError; end

  Result = Data.define(:response, :document)

  FEED_TYPES = %w[application/rss+xml application/atom+xml application/feed+json application/rdf+xml].freeze
  COMMON_PATHS = %w[/feed /rss.xml /atom.xml /feed.xml /index.xml].freeze
  MAX_SECONDS = 20 # someone is waiting for the page

  def self.normalize(input)
    url = input.to_s.strip.sub(%r{\Afeed:(//)?(?=https?:)}i, "").sub(%r{\Afeed://}i, "https://")
    url = "https://#{url}" unless url.match?(%r{\A[a-z][a-z0-9+.-]*://}i)
    url.sub(/#.*\z/m, "")
  end

  def self.find(input) = new(normalize(input)).find

  def initialize(url)
    @url = url
    @deadline = now + MAX_SECONDS
  end

  def find
    page = FeedFetcher.fetch(@url)
    result = parse(page) and return result

    (linked_feeds(page) + guesses(page)).uniq.each do |url|
      break if now > @deadline
      result = try(url) and return result
    end
    raise NotFound, "There's no feed at that address"
  rescue FeedFetcher::Error => e
    raise NotFound, e.message
  end

  private
    def now = Process.clock_gettime(Process::CLOCK_MONOTONIC)

    def parse(response)
      Result.new(response:, document: FeedDocument.new(response))
    rescue FeedDocument::NotAFeed
      nil
    end

    def try(url)
      parse FeedFetcher.fetch(url)
    rescue FeedFetcher::Error
      nil
    end

    def linked_feeds(page)
      links = Nokogiri::HTML5(page.body).css("link[rel~=alternate][href]")
      links.select { |link| FEED_TYPES.include?(link["type"].to_s.downcase.strip) }
        .first(3).filter_map { |link| join(page.url, link["href"]) }
    rescue ArgumentError # nested absurdly deep
      []
    end

    def guesses(page) = COMMON_PATHS.filter_map { |path| join(page.url, path) }

    def join(base, path)
      URI.join(base, path.strip).to_s
    rescue URI::Error
      nil
    end
end
