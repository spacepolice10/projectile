import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [ "dialog", "wrap" ]

  disconnect() {
    this.#cancelClear()
    if (this.hasDialogTarget && this.dialogTarget.open) {
      this.dialogTarget.close()
    }
  }

  intercept(event) {
    if (event.defaultPrevented || event.button !== 0) return
    if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return

    const workspaceLink = event.target.closest("a[data-workspace-dialog]")
    if (workspaceLink && this.hasDialogTarget && this.dialogTarget.open && this.dialogTarget.contains(workspaceLink)) {
      this.close()
      return
    }

    const link = event.target.closest("a[data-tray-dialog]")
    if (!link || (this.hasDialogTarget && this.dialogTarget.contains(link))) return

    event.preventDefault()
    this.open(link.href, link.dataset.trayDialogLabel)
  }

  open(url, label) {
    if (!this.hasDialogTarget || !url) return

    this.#cancelClear()
    this.dialogTarget.setAttribute("aria-label", label || "Tray")
    this.wrapTarget.setAttribute("src", url)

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
      this.wrapTarget.removeAttribute("src")
      this.wrapTarget.innerHTML = ""
    }, delay)
  }

  #cancelClear() {
    if (!this.clearTimeout) return
    window.clearTimeout(this.clearTimeout)
    this.clearTimeout = null
  }
}
