import { Controller } from "@hotwired/stimulus"
import { defaultDialogArea, isMobileViewport, openDialog } from "dialog"

export default class extends Controller {
  static values = {
    query: { type: String, default: "(width > 40rem)" }
  }

  sheet = null

  disconnect() {
    this.sheet?.close({ instant: true })
    this.sheet = null
  }

  intercept(event) {
    if (event.defaultPrevented || event.button !== 0) return
    if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return

    const link = event.target.closest("a[data-workspace-dialog]")
    if (!link || this.sheet?.section.contains(link)) return
    if (!window.matchMedia(this.queryValue).matches && link.dataset.workspaceDialogMobile !== "true") return

    event.preventDefault()
    this.open(link.href, link.dataset.workspaceDialogLabel, { side: link.dataset.workspaceDialogSide === "true" })
  }

  open(url, label, { side = false } = {}) {
    if (!url) return

    if (this.sheet?.isOpen()) {
      this.sheet.close({ instant: true })
    }

    const frame = document.createElement("turbo-frame")
    frame.id = "workspace_dialog_frame"
    frame.setAttribute("src", url)

    const mobile = isMobileViewport()
    const snaps = mobile ? null : (side ? null : [ 0.85 ])
    const initial = mobile ? null : (side ? null : 0.85)

    this.sheet = openDialog(defaultDialogArea(), frame, snaps, initial, {
      id: "workspace_dialog",
      className: side ? "workspace-dialog workspace-side-dialog" : "workspace-dialog",
      position: side ? "right" : "bottom",
      maxSize: side ? "min(calc(100cqw - var(--space-h)), 36rem)" : null,
      label: label || "Details",
      onClose: (handle) => {
        if (this.sheet === handle) this.sheet = null
      },
    })
  }

  close(event) {
    if (!this.sheet?.isOpen()) return

    event?.preventDefault()
    const instant = event?.type === "turbo:before-cache"
    this.sheet.close({ instant })
  }
}
