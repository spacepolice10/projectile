import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [ "content", "dialog", "frame", "trigger" ]
  static values = {
    src: String,
    query: { type: String, default: "(width > 80rem)" }
  }

  connect() {
    this.media = window.matchMedia(this.queryValue)
    this.handleMediaChange = this.handleMediaChange.bind(this)
    this.media.addEventListener("change", this.handleMediaChange)
  }

  disconnect() {
    this.media?.removeEventListener("change", this.handleMediaChange)
    this.#cancelClear()
    this.#restoreContent()
    if (this.hasDialogTarget && this.dialogTarget.open) {
      this.dialogTarget.close()
    }
  }

  open() {
    if (!this.hasDialogTarget || this.dialogTarget.open) return

    this.#cancelClear()
    this.#stashContent()
    this.triggerTargets.forEach((trigger) => trigger.setAttribute("aria-expanded", "true"))
    this.frameTarget.setAttribute("src", this.srcValue)
    this.dialogTarget.showModal()
  }

  close(event) {
    if (!this.hasDialogTarget || !this.dialogTarget.open) return

    event?.preventDefault()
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
    this.triggerTargets.forEach((trigger) => trigger.setAttribute("aria-expanded", "false"))
    this.#restoreContent()
    this.#cancelClear()

    const delay = window.matchMedia("(prefers-reduced-motion: reduce)").matches ? 0 : 140
    this.clearTimeout = window.setTimeout(() => {
      if (this.dialogTarget.open) return
      this.frameTarget.removeAttribute("src")
      this.frameTarget.innerHTML = ""
    }, delay)
  }

  handleMediaChange() {
    if (this.media.matches && this.hasDialogTarget && this.dialogTarget.open) {
      this.dialogTarget.close()
    }
  }

  #stashContent() {
    if (!this.hasContentTarget || this.stashedContent) return

    this.contentAnchor = document.createComment("workspace-sidebar-content")
    this.stashedContent = this.contentTarget
    this.stashedContent.replaceWith(this.contentAnchor)
  }

  #restoreContent() {
    if (!this.stashedContent || !this.contentAnchor) return

    this.contentAnchor.replaceWith(this.stashedContent)
    this.stashedContent = null
    this.contentAnchor = null
  }

  #cancelClear() {
    if (!this.clearTimeout) return
    window.clearTimeout(this.clearTimeout)
    this.clearTimeout = null
  }
}
