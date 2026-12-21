import { Controller } from "@hotwired/stimulus"
import AutoSave from "auto_save"

export default class extends Controller {
  static targets = [ "failure", "status", "submit" ]
  static values = { delay: Number }

  connect() {
    this.savedAt = null
    this.autosave = new AutoSave({
      snapshot: () => this.snapshot(),
      delay: this.hasDelayValue ? this.delayValue : undefined,
      save: (body) => this.persist(body),
      onSave: (response) => {
        this.savedAt = Date.now()
        this.#startClock()
        this.showState("idle")
        this.dispatch("saved", { detail: { response } })
      },
      onStateChange: (state) => this.showState(state)
    })
    this.showState("idle")
    this.submitTargets.forEach((button) => button.hidden = true)
  }

  disconnect() {
    this.#stopClock()
    this.saveImmediately()
  }

  scheduleSave() {
    this.autosave.change()
  }

  save() {
    this.scheduleSave()
    this.saveImmediately()
  }

  saveImmediately() {
    this.autosave.saveImmediately()
  }

  warnIfUnsaved(event) {
    if (!this.autosave.hasUnsavedChanges) return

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

  async persist(body) {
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
    this.currentState = state
    if (this.hasFailureTarget) this.failureTarget.hidden = state !== "failed"
    this.#renderStatus()
  }

  #renderStatus() {
    if (!this.hasStatusTarget) return

    if (this.currentState === "saving") {
      this.statusTarget.textContent = "Saving…"
    } else if (this.currentState === "failed") {
      this.statusTarget.textContent = ""
    } else if (this.savedAt) {
      this.statusTarget.textContent = this.#formatElapsed(Date.now() - this.savedAt)
    } else {
      this.statusTarget.textContent = "Not saved yet"
    }
  }

  #formatElapsed(ms) {
    const seconds = Math.max(0, Math.floor(ms / 1000))
    if (seconds < 5) return "Saved just now"
    if (seconds < 60) return `Saved ${seconds} seconds ago`
    const minutes = Math.floor(seconds / 60)
    if (minutes < 60) return `Saved ${minutes} ${minutes === 1 ? "minute" : "minutes"} ago`
    const hours = Math.floor(minutes / 60)
    return `Saved ${hours} ${hours === 1 ? "hour" : "hours"} ago`
  }

  #startClock() {
    if (this.clockTimer) return
    this.clockTimer = window.setInterval(() => this.#renderStatus(), 1000)
  }

  #stopClock() {
    if (!this.clockTimer) return
    window.clearInterval(this.clockTimer)
    this.clockTimer = null
  }
}
