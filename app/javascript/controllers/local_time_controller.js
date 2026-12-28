import { Controller } from "@hotwired/stimulus"

const format = new Intl.DateTimeFormat(undefined, { dateStyle: "medium", timeStyle: "short" })

// Shows a <time> in the reader's own time zone and language.
export default class extends Controller {
  connect() {
    this.element.textContent = format.format(new Date(this.element.dateTime))
  }
}
