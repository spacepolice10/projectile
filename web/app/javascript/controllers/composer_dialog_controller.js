import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [ "dialog", "backdrop", "frame" ]

  open() {
    document.getElementById("tabbar_dialog")?.close()

    const kind = this.frameTarget.querySelector("[data-composer-kind]")?.dataset.composerKind
    if (kind) {
      this.dialogTarget.dataset.composerKind = kind
    } else {
      delete this.dialogTarget.dataset.composerKind
    }

    this.backdropTarget.hidden = false
    if (!this.dialogTarget.open) {
      this.dialogTarget.show()
    }

    this.#focusEditor()
  }

  close(event) {
    if (!this.dialogTarget.open) return

    event?.preventDefault()
    this.dialogTarget.close()
    this.reset()
  }

  handleSubmitEnd(event) {
    if (!event.detail.success) return
    if (event.target.dataset.composerCloseOnSubmit === "true") {
      this.close()
    }
  }

  reset() {
    this.backdropTarget.hidden = true
    delete this.dialogTarget.dataset.composerKind
    this.frameTarget.removeAttribute("src")
    this.frameTarget.innerHTML = ""
  }

  disconnect() {
    if (this.dialogTarget.open) this.dialogTarget.close()
  }

  #focusEditor() {
    requestAnimationFrame(() => {
      const target = this.frameTarget.querySelector(".lexxy-editor__content, [autofocus]")
      target?.focus()
    })
  }
}
