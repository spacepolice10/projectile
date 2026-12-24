import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [ "dialog", "frame" ]
  static values = {
    query: { type: String, default: "(width > 40rem)" }
  }

  disconnect() {
    this.#cancelClear()
    if (this.hasDialogTarget && this.dialogTarget.open) {
      this.dialogTarget.close()
    }
  }

  intercept(event) {
    if (event.defaultPrevented || event.button !== 0) return
    if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return

    const link = event.target.closest("a[data-workspace-dialog]")
    if (!link || this.dialogTarget.contains(link)) return
    if (!window.matchMedia(this.queryValue).matches && link.dataset.workspaceDialogMobile !== "true") return

    event.preventDefault()
    this.open(link.href, link.dataset.workspaceDialogLabel, { side: link.dataset.workspaceDialogSide === "true" })
  }

  open(url, label, { side = false } = {}) {
    if (!this.hasDialogTarget || !url) return

    this.#cancelClear()
    this.dialogTarget.classList.toggle("workspace-side-dialog", side)
    if (label) {
      this.dialogTarget.setAttribute("aria-label", label)
    } else {
      this.dialogTarget.setAttribute("aria-label", "Details")
    }

    this.frameTarget.setAttribute("src", url)
    if (!this.dialogTarget.open) {
      this.dialogTarget.showModal()
    }
  }

  close(event) {
    if (!this.hasDialogTarget || !this.dialogTarget.open) return

    event?.preventDefault()
    if (this.dialogTarget.contains(document.activeElement)) {
      document.activeElement.blur()
    }
    this.dialogTarget.close()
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

  reset() {
    this.#cancelClear()
    const delay = window.matchMedia("(prefers-reduced-motion: reduce)").matches ? 0 : 140
    this.clearTimeout = window.setTimeout(() => {
      if (this.dialogTarget.open) return
      this.dialogTarget.classList.remove("workspace-side-dialog")
      this.frameTarget.removeAttribute("src")
      this.frameTarget.innerHTML = ""
    }, delay)
  }

  #cancelClear() {
    if (!this.clearTimeout) return
    window.clearTimeout(this.clearTimeout)
    this.clearTimeout = null
  }
}
