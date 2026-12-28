import { Controller } from "@hotwired/stimulus"

const SAVE_DELAY = 1000
const REFRESH_INTERVAL = 5 * 60 * 1000

// Marks stories read once they've scrolled off the top or been opened, and keeps
// the unread counts up to date.
export default class extends Controller {
  static targets = ["story", "count"]
  static values = { readsUrl: String, countsUrl: String }

  initialize() {
    this.pending = new Set()
    // Reaching far below the screen means that stories only ever leave at the top,
    // even when someone jumps straight past them.
    this.observer = new IntersectionObserver((entries) => this.scrolled(entries), { rootMargin: "0px 0px 1000000px 0px" })
  }

  connect() {
    this.save = this.save.bind(this)
    this.saveWhenHidden = () => document.hidden && this.save()
    document.addEventListener("visibilitychange", this.saveWhenHidden)
    this.refreshTimer = setInterval(() => this.refresh(), REFRESH_INTERVAL)
  }

  disconnect() {
    document.removeEventListener("visibilitychange", this.saveWhenHidden)
    clearInterval(this.refreshTimer)
    this.observer.disconnect()
    this.save()
  }

  storyTargetConnected(story) {
    if (!("read" in story.dataset)) this.observer.observe(story)
  }

  scrolled(entries) {
    for (const { isIntersecting, boundingClientRect, target } of entries) {
      if (!isIntersecting && boundingClientRect.height > 0 && boundingClientRect.bottom <= 0) this.markRead(target)
    }
  }

  open(event) {
    if (event.type === "auxclick" && event.button !== 1) return
    this.markRead(event.target.closest("article"))
  }

  markRead(story) {
    if ("read" in story.dataset) return
    story.dataset.read = ""
    this.observer.unobserve(story)
    this.pending.add(story.dataset.id)
    this.timer ||= setTimeout(this.save, SAVE_DELAY)
  }

  async save() {
    clearTimeout(this.timer)
    this.timer = null
    if (this.pending.size === 0) return

    const ids = [...this.pending].slice(0, 200)
    ids.forEach((id) => this.pending.delete(id))
    const body = new FormData()
    ids.forEach((id) => body.append("entry_ids[]", id))

    try {
      // keepalive lets the request finish if the page is being closed.
      await this.request(this.readsUrlValue, { method: "POST", body, keepalive: true })
    } catch {
      ids.forEach((id) => this.pending.add(id)) // goes along with the next save
    }
  }

  refresh() {
    if (!document.hidden) this.request(this.countsUrlValue).catch(() => {})
  }

  async request(url, options = {}) {
    const token = document.querySelector("meta[name=csrf-token]")?.content
    const response = await fetch(url, { ...options, headers: { Accept: "application/json", "X-CSRF-Token": token } })
    if (!response.ok || response.redirected) throw new Error(`HTTP ${response.status}`)
    this.showCounts(await response.json())
  }

  showCounts(counts) {
    const all = Object.values(counts).reduce((sum, count) => sum + count, 0)
    for (const badge of this.countTargets) {
      const count = badge.dataset.key === "all" ? all : counts[badge.dataset.key] || 0
      badge.textContent = count
      badge.hidden = count === 0
      badge.setAttribute("aria-label", `${count} unread`)
    }
  }
}
