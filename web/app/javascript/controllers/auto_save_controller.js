import { Controller } from "@hotwired/stimulus"
import AutoSave from "auto_save"

export default class extends Controller {
  static targets = [ "saving", "failure", "submit" ]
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
    if (this.hasSavingTarget) this.savingTarget.hidden = state !== "saving"
    if (this.hasFailureTarget) this.failureTarget.hidden = state !== "failed"
  }
}
