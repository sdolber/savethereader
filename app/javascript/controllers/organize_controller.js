import { Controller } from "@hotwired/stimulus"
import Sortable from "sortablejs"

// Drag and drop for the Organize page. Dropping only fills in and submits the
// page's own forms, so the server's answer always decides what is shown.
export default class extends Controller {
  static targets = ["groups", "feeds", "order"]

  initialize() {
    this.sortables = new Map()
  }

  groupsTargetConnected(element) {
    this.add(element, { handle: "[data-group-handle]", draggable: "[data-group-id]", onEnd: (event) => this.reorder(event) })
  }

  feedsTargetConnected(element) {
    this.add(element, { handle: "[data-feed-handle]", group: "feeds", sort: false, onAdd: (event) => this.move(event) })
  }

  groupsTargetDisconnected(element) { this.remove(element) }
  feedsTargetDisconnected(element) { this.remove(element) }

  // Dragging a group moves the list inside it, which Stimulus reports as removed
  // and added again. Rebuilding that list's Sortable would cancel the drag.
  add(element, options) {
    if (this.sortables.has(element)) return
    this.sortables.set(element, Sortable.create(element, { animation: 150, ...options }))
  }

  remove(element) {
    if (element.isConnected) return
    this.sortables.get(element)?.destroy()
    this.sortables.delete(element)
  }

  move({ item, to }) {
    const select = item.querySelector("select")
    select.value = to.dataset.group
    select.form.requestSubmit()
  }

  reorder({ oldIndex, newIndex }) {
    if (oldIndex === newIndex) return

    this.orderTarget.querySelectorAll("[name='ids[]']").forEach((input) => input.remove())
    for (const group of this.groupsTarget.querySelectorAll("[data-group-id]")) {
      const input = Object.assign(document.createElement("input"), { type: "hidden", name: "ids[]", value: group.dataset.groupId })
      this.orderTarget.append(input)
    }
    this.orderTarget.requestSubmit()
  }

  // The "Group" menu of a feed: the way to move it without dragging.
  submit(event) {
    event.target.form.requestSubmit()
  }
}
