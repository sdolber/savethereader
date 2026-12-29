# OPML is the file format readers use to exchange lists of feeds.
class Opml
  class Invalid < StandardError; end

  MAX_BYTES = 5.megabytes
  MAX_FEEDS = 1000

  Result = Data.define(:added, :already_there, :skipped)

  def self.export(user)
    by_group = user.subscriptions.includes(:feed).sort_by { |s| s.feed.title.downcase }.group_by(&:group_id)
    outline = ->(xml, subscription) do
      feed = subscription.feed
      xml.outline({ type: "rss", text: feed.title, title: feed.title, xmlUrl: feed.url, htmlUrl: feed.site_url }.compact)
    end

    Nokogiri::XML::Builder.new(encoding: "UTF-8") do |xml|
      xml.opml(version: "2.0") do
        xml.head { xml.title "Save The Reader subscriptions" }
        xml.body do
          user.groups.order(:position, :name).each do |group|
            xml.outline(text: group.name, title: group.name) { by_group[group.id]&.each { |s| outline.(xml, s) } }
          end
          by_group[nil]&.each { |s| outline.(xml, s) }
        end
      end
    end.to_xml
  end

  # Subscribes without fetching anything, so that it's quick. The worker then
  # fetches the new feeds.
  def self.import(user, xml) = new(user, xml).import

  def initialize(user, xml)
    @user = user
    @outlines = Nokogiri::XML(xml).xpath("//*[local-name()='body']//*[local-name()='outline']").select { |o| o["xmlUrl"].present? }
    raise Invalid, "That file doesn't list any feeds" if @outlines.empty?
  rescue Nokogiri::XML::SyntaxError
    raise Invalid, "That file isn't OPML"
  end

  def import
    wanted = @outlines.filter_map { |outline| read(outline) }.uniq { |feed| feed[:url] }.first(MAX_FEEDS)
    raise Invalid, "None of the feeds in that file have a usable address" if wanted.empty?

    added = ApplicationRecord.transaction do
      Feed.insert_all(wanted.map { |feed| feed.slice(:url, :title) }, unique_by: :url)
      feed_ids = Feed.where(url: wanted.pluck(:url)).pluck(:url, :id).to_h
      group_ids = find_or_create_groups(wanted.pluck(:group).compact)

      # Feeds already followed keep the group they're in.
      rows = wanted.map do |feed|
        { feed_id: feed_ids.fetch(feed[:url]), group_id: group_ids[feed[:group]&.downcase], caught_up_at: Subscription.default_caught_up_at }
      end
      @user.subscriptions.insert_all(rows, unique_by: %i[user_id feed_id]).length
    end

    RefreshDueFeedsJob.perform_later
    Result.new(added:, already_there: wanted.size - added, skipped: @outlines.size - wanted.size)
  end

  private
    def read(outline)
      url = FeedFinder.normalize(outline["xmlUrl"])
      return unless url.match?(Feed::URL_FORMAT) && url.length <= Feed::MAX_URL

      { url:, title: (outline["title"].presence || outline["text"].presence || URI(url).host).squish.truncate(255), group: group_name(outline) }
    rescue URI::Error
      nil
    end

    # Groups can be nested in OPML but not here: the closest one counts.
    def group_name(outline)
      parent = outline.parent
      return unless parent.element? && parent.name == "outline"
      (parent["title"].presence || parent["text"]).to_s.squish.truncate(50).presence
    end

    def find_or_create_groups(names)
      ids = @user.groups.to_h { |group| [ group.name.downcase, group.id ] }
      names.uniq(&:downcase).each { |name| ids[name.downcase] ||= @user.groups.create!(name:, position: ids.size).id }
      ids
    end
end
