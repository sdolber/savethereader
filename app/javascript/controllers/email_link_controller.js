import { Controller } from "@hotwired/stimulus"

// Finishes Supabase invite and password reset links, whose tokens arrive in
// the URL fragment. See EmailLinksController.
export default class extends Controller {
  static targets = ["token"]

  connect() {
    const params = new URLSearchParams(location.hash.slice(1))
    const usable = ["invite", "recovery"].includes(params.get("type")) && params.has("refresh_token")
    if (!usable && !params.has("error_code")) return

    history.replaceState(history.state, "", location.pathname + location.search)
    // An expired link posts an empty token, and the server explains.
    this.tokenTarget.value = params.get("refresh_token") || ""
    this.element.requestSubmit()
  }
}
