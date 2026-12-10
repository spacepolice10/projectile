export default class AutoSave {
  #saved
  #latest
  #timer
  #saving = false

  constructor({ initialValue, save, onSave = () => {}, onStateChange = () => {}, delay = 500 }) {
    this.#saved = this.#latest = initialValue
    this.save = save
    this.onSave = onSave
    this.onStateChange = onStateChange
    this.delay = delay
  }

  change(value) {
    this.#latest = value
    if (this.#latest === this.#saved && !this.#saving) this.onStateChange("idle")
    this.#schedule()
  }

  async flush() {
    clearTimeout(this.#timer)
    this.#timer = null
    if (this.#saving || this.#latest === this.#saved) return

    const value = this.#latest
    this.#saving = true
    this.onStateChange("saving")

    let response
    try {
      response = await this.save(value)
      this.#saved = value
    } catch {
      this.onStateChange(this.#latest === this.#saved ? "idle" : "failed")
      return
    } finally {
      this.#saving = false
      if (this.#latest !== value) this.#schedule()
    }

    this.onStateChange("idle")
    this.onSave(response)
  }

  #schedule() {
    if (this.#saving || this.#timer || this.#latest === this.#saved) return
    this.#timer = setTimeout(() => this.flush(), this.delay)
  }
}
