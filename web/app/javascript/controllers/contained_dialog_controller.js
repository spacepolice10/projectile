import { Controller } from "@hotwired/stimulus"
import { isMobileViewport, openDialog } from "dialog"

export default class extends Controller {
  static targets = [ "area", "template", "trigger" ]

  sheet = null
  inertElements = []

  open() {
    if (!this.hasAreaTarget || !this.hasTemplateTarget || this.sheet?.isOpen()) return

    this.triggerTarget.setAttribute("aria-expanded", "true")
    this.inertElements = [ ...this.element.children ].filter(
      (element) => element !== this.areaTarget && !element.inert
    )
    this.inertElements.forEach((element) => {
      element.inert = true
    })

    const mobile = isMobileViewport()
    const snaps = mobile ? [ 0.5, 0.85 ] : [ 0.45 ]
    const initial = mobile ? 0.5 : 0.45

    this.sheet = openDialog(this.areaTarget, this.templateTarget, snaps, initial, {
      id: "tabbar_dialog",
      className: "tabbar-dialog",
      position: "bottom",
      label: "Quick add",
      modal: false,
      responsive: false,
      restoreFocus: this.triggerTarget,
      onClose: (handle) => {
        if (this.sheet === handle) this.sheet = null
        this.#restoreInert()
        if (this.hasTriggerTarget) {
          this.triggerTarget.setAttribute("aria-expanded", "false")
        }
      },
    })
  }

  close(event) {
    if (!this.sheet?.isOpen()) return

    event?.preventDefault()
    const instant = event?.type === "turbo:before-cache"
    this.sheet.close({ instant })
  }

  disconnect() {
    this.sheet?.close({ instant: true })
    this.sheet = null
    this.#restoreInert()
  }

  #restoreInert() {
    this.inertElements.forEach((element) => {
      element.inert = false
    })
    this.inertElements = []
  }
}
