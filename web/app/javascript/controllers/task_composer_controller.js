import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [ "editor" ]

  submitOnEnter(event) {
    if (event.key !== "Enter") return
    if (event.isComposing || event.shiftKey || event.ctrlKey || event.altKey || event.metaKey) return

    event.preventDefault()

    const text = this.editorTarget.editorContentElement?.textContent ?? this.editorTarget.value
    if (!text?.trim() || this.element.hasAttribute("aria-busy")) return

    this.element.requestSubmit()
  }

  remember() {
    this.submittedValue = this.editorTarget.value
  }

  reset(event) {
    if (!event.detail.success) return

    if (this.submittedValue === undefined || this.editorTarget.value === this.submittedValue) {
      this.editorTarget.value = ""
    }
    this.editorTarget.focus()
  }
}
