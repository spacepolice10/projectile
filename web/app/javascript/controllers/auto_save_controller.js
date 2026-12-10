import { Controller } from "@hotwired/stimulus"
import AutoSave from "auto_save"

export default class extends Controller {
  static targets = [ "saving", "failure", "submit" ]
  static values = { delay: { type: Number, default: 500 } }

  connect() {
    this.queue = new AutoSave({
      initialValue: this.snapshot(),
      delay: this.delayValue,
      save: (body) => this.save(body),
      onSave: (response) => this.dispatch("saved", { detail: { response } }),
      onStateChange: (state) => this.showState(state)
    })
    this.submitTargets.forEach((button) => button.hidden = true)
  }

  queueSave() {
    this.queue.change(this.snapshot())
  }

  submit(event) {
    event.preventDefault()
    this.queueSave()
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
