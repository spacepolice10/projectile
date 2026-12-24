import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"
import { debounce } from "helpers/debounce"
import { navigateCombobox } from "helpers/combobox"

const DEFAULT_DEBOUNCE_MS = 80
const EDITABLE_SELECTOR = "input, textarea, select, [contenteditable], [role=textbox], lexxy-editor, .lexxy-editor__content"

export default class extends Controller {
  static targets = [ "dialog", "form", "input", "item" ]
  static values = {
    path: String,
    debounceMs: { type: Number, default: DEFAULT_DEBOUNCE_MS },
  }

  #abort = null
  #debouncedSearch = null
  #currentPosition = -1

  connect() {
    this.#debouncedSearch = debounce(() => this.#performSearch(), this.debounceMsValue)
    this.#selectFirstItem()
  }

  disconnect() {
    this.#cancelPendingSearch()
    if (this.hasDialogTarget && this.dialogTarget.open) {
      this.dialogTarget.close()
    }
  }

  intercept(event) {
    if (event.defaultPrevented || event.button !== 0) return
    if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return

    const trigger = event.target.closest("[data-search-open]")
    if (!trigger) return

    event.preventDefault()
    this.open()
  }

  openShortcut(event) {
    if (event.defaultPrevented) return
    if (event.target.closest?.(EDITABLE_SELECTOR)) return
    if (document.querySelector("dialog[open]")) return

    event.preventDefault()
    this.open()
  }

  typeToSearch(event) {
    if (event.defaultPrevented || event.isComposing || event.keyCode === 229 || event.repeat) return
    if (event.ctrlKey || event.metaKey || event.altKey) return
    if (!/^\p{L}$/u.test(event.key)) return
    if (event.target.closest?.(EDITABLE_SELECTOR)) return
    if (document.querySelector("dialog[open]")) return

    event.preventDefault()
    this.open(event.key)
  }

  open(initialQuery = null) {
    if (!this.hasDialogTarget) return

    document.getElementById("tabbar_dialog")?.close()

    if (initialQuery !== null) {
      this.inputTarget.value = initialQuery
    }

    if (!this.dialogTarget.open) {
      this.dialogTarget.showModal()
    }

    this.inputTarget.focus({ preventScroll: true })
    const end = this.inputTarget.value.length
    this.inputTarget.setSelectionRange(end, end)

    if (initialQuery !== null) {
      this.inputTarget.dispatchEvent(new Event("input", { bubbles: true }))
    }
  }

  close() {
    this.#cancelPendingSearch()
    if (this.hasDialogTarget && this.dialogTarget.open) {
      this.dialogTarget.close()
    }
  }

  reset() {
    this.#cancelPendingSearch()
    if (!this.hasInputTarget) return

    this.inputTarget.value = ""
    this.#abort = new AbortController()
    this.#performSearch()
  }

  closeOnBackdrop(event) {
    if (event.target !== this.dialogTarget) return

    const rect = this.dialogTarget.getBoundingClientRect()
    const outside =
      event.clientX < rect.left ||
      event.clientX > rect.right ||
      event.clientY < rect.top ||
      event.clientY > rect.bottom

    if (outside) this.close()
  }

  preventSubmit(event) {
    event.preventDefault()
  }

  search() {
    this.#cancelPendingSearch()
    this.#abort = new AbortController()
    this.#debouncedSearch()
  }

  clear() {
    this.inputTarget.value = ""
    this.#cancelPendingSearch()
    this.#abort = new AbortController()
    this.#performSearch()
    this.inputTarget.focus()
  }

  navigate(event) {
    if (event.key === "ArrowDown") {
      event.preventDefault()
      this.#move("down")
    } else if (event.key === "ArrowUp") {
      event.preventDefault()
      this.#move("up")
    } else if (event.key === "Enter") {
      event.preventDefault()
      this.#activate()
    } else if (event.key === "Escape") {
      if (!this.inputTarget.value.trim()) return

      event.preventDefault()
      event.stopPropagation()
      this.clear()
    }
  }

  itemTargetConnected() {
    this.#selectFirstItem()
  }

  itemTargetDisconnected() {
    this.#selectFirstItem()
  }

  #activate() {
    if (this.#currentPosition < 0) return

    const item = this.itemTargets[this.#currentPosition]
    if (!item) return

    item.click()
  }

  #move(direction) {
    this.#currentPosition = navigateCombobox(
      this.#currentPosition,
      direction,
      this.itemTargets.length,
    )
    if (this.#currentPosition >= 0) {
      this.itemTargets[this.#currentPosition].scrollIntoView({ behavior: "instant", block: "nearest" })
    }
    this.#updateItems()
  }

  #updateItems() {
    this.itemTargets.forEach((item, index) => {
      item.setAttribute("aria-selected", String(index === this.#currentPosition))
    })
  }

  #selectFirstItem() {
    this.#currentPosition = this.itemTargets.length > 0 ? 0 : -1
    this.#updateItems()
  }

  async #performSearch() {
    if (!this.#abort || this.#abort.signal.aborted) return

    const url = new URL(this.pathValue || "/search", window.location.origin)
    const searchTerm = this.inputTarget.value.trim()
    if (searchTerm) {
      url.searchParams.set("search_term", searchTerm)
    }

    try {
      const response = await fetch(url, {
        headers: { Accept: "text/vnd.turbo-stream.html" },
        signal: this.#abort.signal,
      })
      if (!response.ok) return

      const html = await response.text()
      Turbo.renderStreamMessage(html)
    } catch (error) {
      if (error.name !== "AbortError") console.error("Search failed:", error)
    }
  }

  #cancelPendingSearch() {
    this.#abort?.abort()
    this.#abort = null
  }
}
