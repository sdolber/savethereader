module SidebarHelper
  # [[group or nil, subscriptions], ...] with ungrouped feeds last.
  def sidebar_groups
    subscriptions = current_user.subscriptions.includes(:feed).sort_by { |s| s.feed.title.downcase }.group_by(&:group_id)
    groups = current_user.groups.order(:position, :name).map { |group| [ group, subscriptions[group.id] || [] ] }
    subscriptions[nil] ? groups << [ nil, subscriptions[nil] ] : groups
  end

  def unread_badge(key, count)
    tag.span count, hidden: count.zero?, class: "ml-auto rounded-full bg-stone-200 px-2 text-xs leading-5 text-stone-700 tabular-nums",
      aria: { label: "#{count} unread" }, data: { reader_target: "count", key: }
  end

  def sidebar_link(name, path, current:, key:, count:)
    link_to path, aria: { current: ("page" if current) }, class: "flex items-center gap-2 rounded-md px-2 py-1 hover:bg-stone-200 aria-[current=page]:bg-sky-700 aria-[current=page]:text-white" do
      tag.span(name, class: "truncate") + unread_badge(key, count)
    end
  end
end
