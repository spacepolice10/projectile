import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [ "editor" ]

  submitOnEnter(event) {
    if (event.key !== "Enter") return
    if (event.isComposing || event.shiftKey || event.ctrlKey || event.altKey || event.metaKey) return
    if (this.editorTarget.hasOpenPrompt) return

    event.preventDefault()

    const text = this.editorTarget.editorContentElement?.textContent ?? ""
    if (text.trim().length === 0) return

    this.element.requestSubmit()
  }

  reset(event) {
    if (!event.detail.success) return

    this.editorTarget.value = ""
    this.editorTarget.focus()
  }
}
