import { Controller } from "@hotwired/stimulus"
import AutoSave from "auto_save"

export default class extends Controller {
  static targets = [ "failure", "submit" ]
  static values = { delay: Number }

  connect() {
    this.queue = new AutoSave({
      snapshot: () => this.snapshot(),
      delay: this.hasDelayValue ? this.delayValue : undefined,
      save: (body) => this.save(body),
      onSave: (response) => this.dispatch("saved", { detail: { response } }),
      onStateChange: (state) => this.showState(state)
    })
    this.showState("idle")
    this.submitTargets.forEach((button) => button.hidden = true)
  }

  disconnect() {
    this.flush()
  }

  queueSave() {
    this.queue.change()
  }

  saveNow() {
    this.queue.change()
    this.flush()
  }

  flush() {
    this.queue.flush()
  }

  warnIfUnsaved(event) {
    if (!this.queue.hasUnsavedChanges) return

    if (event.type === "beforeunload") {
      event.preventDefault()
      event.returnValue = true
    } else if (!window.confirm("Some changes aren’t saved. Leave anyway?")) {
      event.preventDefault()
    }
  }

  snapshot() {
    return new URLSearchParams(new FormData(this.element)).toString()
  }

  async save(body) {
    const response = await fetch(this.element.action, {
      method: this.element.method,
      headers: {
        "Accept": "application/json",
        "Content-Type": "application/x-www-form-urlencoded;charset=UTF-8",
        "Prefer": "return=minimal"
      },
      body,
      redirect: "error"
    })
    if (!response.ok) throw new Error(`Autosave failed: ${response.status}`)
    return response
  }

  showState(state) {
    if (this.hasFailureTarget) this.failureTarget.hidden = state !== "failed"
  }
}
