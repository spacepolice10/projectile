import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [ "editor" ]

  submitOnShortcut(event) {
    if (event.key !== "Enter") return
    if (!(event.metaKey || event.ctrlKey) || event.isComposing) return

    event.preventDefault()
    if (this.#isBlank) return

    this.element.requestSubmit()
  }

  guardBlank(event) {
    if (this.#isBlank) {
      event.preventDefault()
    }
  }

  reset(event) {
    if (!event.detail.success) return

    this.editorTarget.value = ""
    this.editorTarget.focus()
  }

  get #isBlank() {
    const text = this.editorTarget.editorContentElement?.textContent ?? ""
    return text.trim().length === 0
  }
}
