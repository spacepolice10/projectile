import { Controller } from "@hotwired/stimulus"
import { defaultDialogArea, isMobileViewport, openDialog } from "dialog"

export default class extends Controller {
  sheet = null

  disconnect() {
    this.sheet?.close({ instant: true })
    this.sheet = null
  }

  intercept(event) {
    if (event.defaultPrevented || event.button !== 0) return
    if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return

    const link = event.target.closest("a[data-tray-dialog]")
    if (!link || this.sheet?.section.contains(link)) return

    event.preventDefault()
    this.open(link.href, link.dataset.trayDialogLabel)
  }

  open(url, label) {
    if (!url) return

    if (this.sheet?.isOpen()) {
      this.sheet.close({ instant: true })
    }

    const frame = document.createElement("turbo-frame")
    frame.id = "tray_dialog_wrap"
    frame.setAttribute("src", url)

    const mobile = isMobileViewport()
    const snaps = mobile ? null : [ 0.8 ]
    const initial = mobile ? null : 0.8

    this.sheet = openDialog(defaultDialogArea(), frame, snaps, initial, {
      id: "tray_dialog",
      className: "tray-dialog",
      position: "bottom",
      label: label || "Tray",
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
