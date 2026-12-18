import { Controller } from "@hotwired/stimulus"
import { debounce } from "helpers/debounce"

const DEFAULT_DEBOUNCE_MS = 80

export default class extends Controller {
  static targets = [ "input", "section" ]
  static values = {
    path: String,
    debounceMs: { type: Number, default: DEFAULT_DEBOUNCE_MS },
  }

  #debouncedReplace = null

  connect() {
    this.#debouncedReplace = debounce(() => this.#replaceSection(), this.debounceMsValue)
  }

  input() {
    this.#debouncedReplace()
  }

  cleanup() {
    this.inputTarget.value = ""
    this.inputTarget.dispatchEvent(new Event("input", { bubbles: true }))
    this.inputTarget.focus()
  }

  // Replacing only the results frame keeps the input intact so the caret survives typing.
  #replaceSection() {
    const searchTerm = this.inputTarget.value.trim()
    this.#load(searchTerm ? { search_term: searchTerm } : {})
  }

  #load(params) {
    if (!this.hasSectionTarget) return

    const url = new URL(this.pathValue || "/search", window.location.origin)
    Object.entries(params).forEach(([ key, value ]) => url.searchParams.set(key, value))

    this.sectionTarget.src = `${url.pathname}${url.search}`
  }
}
