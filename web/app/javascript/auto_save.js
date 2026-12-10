export default class AutoSave {
  #saved
  #timer
  #dirty = false
  #saving = false
  #queuedSnapshot

  constructor({ snapshot, save, onSave = () => {}, onStateChange = () => {}, delay = 3000 }) {
    this.snapshot = snapshot
    this.save = save
    this.onSave = onSave
    this.onStateChange = onStateChange
    this.delay = delay
    this.#saved = snapshot()
  }

  get hasUnsavedChanges() {
    return this.#dirty || this.#saving
  }

  change() {
    this.#dirty = true
    this.#queuedSnapshot = undefined
    this.#schedule()
  }

  async flush() {
    clearTimeout(this.#timer)
    this.#timer = null
    if (!this.#dirty) return

    if (this.#saving) {
      this.#queuedSnapshot ??= this.snapshot()
      return
    }

    this.#dirty = false
    const value = this.#queuedSnapshot ?? this.snapshot()
    this.#queuedSnapshot = undefined
    if (value === this.#saved) {
      this.onStateChange("idle")
      return
    }

    this.#saving = true
    this.onStateChange("saving")

    let response
    let saved = false
    try {
      response = await this.save(value)
      this.#saved = value
      saved = true
    } catch {
      return
    } finally {
      const editedDuringSave = this.#dirty
      this.#saving = false
      this.#dirty = editedDuringSave || !saved
      this.onStateChange(saved ? "idle" : "failed")

      if (editedDuringSave) {
        if (this.#queuedSnapshot !== undefined) this.flush()
        else this.#schedule()
      }
    }

    this.onSave(response)
  }

  #schedule() {
    if (this.#saving || this.#timer) return
    this.#timer = setTimeout(() => this.flush(), this.delay)
  }
}
