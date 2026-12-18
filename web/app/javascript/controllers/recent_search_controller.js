import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = {
    searchableType: String,
    searchableId: String,
    url: String,
  }

  record() {
    const csrfToken = document.querySelector("meta[name='csrf-token']")?.content

    fetch(this.urlValue, {
      method: "POST",
      keepalive: true,
      headers: {
        "Content-Type": "application/json",
        "Accept": "application/json",
        ...(csrfToken ? { "X-CSRF-Token": csrfToken } : {}),
      },
      body: JSON.stringify({
        searchable_type: this.searchableTypeValue,
        searchable_id: this.searchableIdValue,
      }),
    })
  }
}
