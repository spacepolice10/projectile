import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"
import { closeAllDialogs, defaultDialogArea, hasOpenDialog, isMobileViewport, openDialog } from "dialog"
import { debounce } from "helpers/debounce"
import { navigateCombobox } from "helpers/combobox"

const DEFAULT_DEBOUNCE_MS = 80
const EDITABLE_SELECTOR = "input, textarea, select, [contenteditable], [role=textbox], lexxy-editor, .lexxy-editor__content"

export default class extends Controller {
  static targets = [ "template", "form", "input", "item" ]
  static values = {
    path: String,
    debounceMs: { type: Number, default: DEFAULT_DEBOUNCE_MS },
  }

  #abort = null
  #debouncedSearch = null
  #currentPosition = -1
  sheet = null

  connect() {
    this.#debouncedSearch = debounce(() => this.#performSearch(), this.debounceMsValue)
  }

  disconnect() {
    this.#cancelPendingSearch()
    this.sheet?.close({ instant: true })
    this.sheet = null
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
    if (hasOpenDialog()) return

    event.preventDefault()
    this.open()
  }

  typeToSearch(event) {
    if (event.defaultPrevented || event.isComposing || event.keyCode === 229 || event.repeat) return
    if (event.ctrlKey || event.metaKey || event.altKey) return
    if (!/^\p{L}$/u.test(event.key)) return
    if (event.target.closest?.(EDITABLE_SELECTOR)) return
    if (hasOpenDialog()) return

    event.preventDefault()
    this.open(event.key)
  }

  open(initialQuery = null) {
    if (!this.hasTemplateTarget) return

    const sidebarArea = document.querySelector("[data-dialog-area='sidebar']")
    if (sidebarArea) closeAllDialogs(sidebarArea, { instant: true })

    if (!this.sheet?.isOpen()) {
      const fragment = this.templateTarget.content.cloneNode(true)
      const header = fragment.querySelector(".search-dialog-header")
      const results = fragment.querySelector("#search_dialog_results")

      const mobile = isMobileViewport()
      const snaps = mobile ? null : [ 0.75 ]
      const initial = mobile ? null : 0.75

      this.sheet = openDialog(defaultDialogArea(), results, snaps, initial, {
        id: "search_dialog",
        className: "search-dialog",
        position: "bottom",
        header,
        labelledBy: "search_dialog_title",
        autoFocus: false,
        onClose: (handle) => {
          if (this.sheet === handle) {
            this.#cancelPendingSearch()
            this.sheet = null
          }
        },
      })
    }

    if (!this.hasInputTarget) return

    if (initialQuery !== null) {
      this.inputTarget.value = initialQuery
    }

    this.inputTarget.focus({ preventScroll: true })
    const end = this.inputTarget.value.length
    this.inputTarget.setSelectionRange(end, end)

    this.#selectFirstItem()

    if (initialQuery !== null) {
      this.inputTarget.dispatchEvent(new Event("input", { bubbles: true }))
    } else {
      this.#cancelPendingSearch()
      this.#abort = new AbortController()
      this.#performSearch()
    }
  }

  close(event) {
    this.#cancelPendingSearch()
    if (!this.sheet?.isOpen()) return

    const instant = event?.type === "turbo:before-cache"
    this.sheet.close({ instant })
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
    if (!this.hasInputTarget) return
    this.inputTarget.value = ""
    this.#cancelPendingSearch()
    this.#abort = new AbortController()
    this.#performSearch()
    this.inputTarget.focus({ preventScroll: true })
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
    if (!this.#abort || this.#abort.signal.aborted || !this.hasInputTarget) return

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
      if (!this.sheet?.isOpen()) return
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
