import { Controller } from "@hotwired/stimulus"
import { defaultDialogArea, openDialog } from "dialog"

export default class extends Controller {
  static targets = [ "content", "trigger" ]
  static values = {
    src: String,
    query: { type: String, default: "(width > 80rem)" }
  }

  sheet = null

  connect() {
    this.media = window.matchMedia(this.queryValue)
    this.handleMediaChange = this.handleMediaChange.bind(this)
    this.media.addEventListener("change", this.handleMediaChange)
  }

  disconnect() {
    this.media?.removeEventListener("change", this.handleMediaChange)
    this.sheet?.close({ instant: true })
    this.sheet = null
    this.#restoreContent()
  }

  open() {
    if (this.sheet?.isOpen()) return

    this.#stashContent()
    this.triggerTargets.forEach((trigger) => trigger.setAttribute("aria-expanded", "true"))

    const frame = document.createElement("turbo-frame")
    frame.id = "workspace_sidebar_dialog_frame"
    frame.setAttribute("src", this.srcValue)

    this.sheet = openDialog(defaultDialogArea(), frame, null, null, {
      id: "workspace_sidebar_dialog",
      className: "workspace-side-dialog",
      position: "right",
      maxSize: "min(calc(100cqw - var(--space-h)), 24rem)",
      label: "Task lists",
      onClose: (handle) => {
        if (this.sheet === handle) this.sheet = null
        this.triggerTargets.forEach((trigger) => trigger.setAttribute("aria-expanded", "false"))
        this.#restoreContent()
      },
    })
  }

  close(event) {
    if (!this.sheet?.isOpen()) return

    event?.preventDefault()
    const instant = event?.type === "turbo:before-cache"
    this.sheet.close({ instant })
  }

  handleMediaChange() {
    if (this.media.matches && this.sheet?.isOpen()) {
      this.sheet.close()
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
}
