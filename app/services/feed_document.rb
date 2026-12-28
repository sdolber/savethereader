# Parses a downloaded feed into plain values that are safe to store and show.
class FeedDocument
  class NotAFeed < StandardError; end

  Item = Data.define(:guid, :title, :url, :author, :content, :published_at)

  MAX_ITEMS = 200
  MAX_CONTENT = 200_000 # characters

  # No class, id, style or data attributes: those could restyle or script our page.
  ALLOWED_TAGS = %w[
    a abbr audio b blockquote br caption cite code dd del div dl dt em figcaption figure h1 h2 h3 h4 h5 h6 hr i img ins
    kbd li mark ol p picture pre q s samp small source span strong sub sup table tbody td tfoot th thead time tr u ul var video
  ].freeze
  ALLOWED_ATTRIBUTES = %w[href src alt title width height colspan rowspan datetime controls].freeze

  # What the cleaned HTML may still contain once we've adjusted links and images.
  STORED_ATTRIBUTES = (ALLOWED_ATTRIBUTES + %w[target rel loading]).freeze

  attr_reader :title, :site_url, :items

  def initialize(response)
    @base_url = response.url
    feed = Feedjira.parse(decode(response))
    raise NotAFeed unless feed.respond_to?(:entries)

    @site_url = web_url(feed.try(:url))
    @title = plain_text(feed.title).presence || URI(@base_url).host
    @items = newest(feed.entries.to_a).filter_map { |entry| build_item(entry) }.uniq(&:guid)
  rescue Feedjira::NoParserAvailable, JSON::ParserError
    raise NotAFeed
  end

  private
    # The XML declaration wins over the HTTP header, which is often wrong.
    def decode(response)
      body = response.body.dup.force_encoding(Encoding::BINARY)
      declared = body[/\A.{0,3}\s*<\?xml[^>]*encoding=["']([\w.-]+)["']/mn, 1]
      declared ||= Encoding::UTF_16.name if body.start_with?("\xFF\xFE".b, "\xFE\xFF".b)
      encoding = begin
        Encoding.find(declared || response.charset || "UTF-8")
      rescue ArgumentError
        Encoding::UTF_8
      end

      text = body.force_encoding(encoding).encode(Encoding::UTF_8, invalid: :replace, undef: :replace).scrub
      text.delete("\u0000").delete_prefix("\uFEFF").sub(/(<\?xml[^>]*encoding=["'])[\w.-]+/, '\1UTF-8').strip
    end

    def newest(entries)
      return entries.first(MAX_ITEMS) unless entries.all?(&:published)
      entries.sort_by.with_index { |entry, i| [ -entry.published.to_i, i ] }.first(MAX_ITEMS)
    end

    def build_item(entry)
      url = web_url(entry.url)
      content = clean_html(entry.content.presence || entry.summary, url || @base_url)
      title = plain_text(entry.title).presence || plain_text(content).truncate(80, separator: " ").presence || "Untitled"
      guid = entry.id.presence || url || Digest::SHA256.hexdigest("#{title}\n#{content}")
      guid = Digest::SHA256.hexdigest(guid) if guid.length > 500

      Item.new(guid:, title: title.truncate(500), url:, author: plain_text(entry.try(:author)).truncate(200).presence,
        content:, published_at: entry.published && [ entry.published, Time.current ].min)
    end

    def plain_text(html)
      Nokogiri::HTML5.fragment(html.to_s.first(MAX_CONTENT)).text.squish
    rescue ArgumentError # nested absurdly deep
      ""
    end

    def clean_html(html, base)
      safe = Rails::HTML5::SafeListSanitizer.new.sanitize(html.to_s.first(MAX_CONTENT), tags: ALLOWED_TAGS, attributes: ALLOWED_ATTRIBUTES)
      fragment = Nokogiri::HTML5.fragment(safe.to_s)

      fragment.css("[href], [src]").each do |node|
        %w[href src].each do |name|
          next unless node[name]
          url = web_url(node[name], base)
          url ? node[name] = url : node.delete(name)
        end
        # Pages are served over HTTPS, where plain HTTP media is blocked.
        node["src"] = node["src"].sub(/\Ahttp:/i, "https:") if node["src"]
      end
      fragment.css("a").each { |a| a["target"], a["rel"] = "_blank", "nofollow noopener noreferrer" }
      fragment.css("img").each { |img| img["loading"] = "lazy" }
      fragment.to_html
    rescue ArgumentError # nested absurdly deep
      ""
    end

    # An absolute http(s) address, or nil.
    def web_url(url, base = @base_url)
      return if url.blank?
      uri = URI.join(base, url.strip)
      uri.to_s if uri.is_a?(URI::HTTP) && uri.host.present? && uri.to_s.length <= 2000
    rescue URI::Error
      nil
    end
end
