export default class AutoSave {
  #saved
  #timer
  #dirty = false
  #saving = false
  #pendingSnapshot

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
    this.#pendingSnapshot = undefined
    this.#schedule()
  }

  async saveImmediately() {
    clearTimeout(this.#timer)
    this.#timer = null
    if (!this.#dirty) return

    if (this.#saving) {
      this.#pendingSnapshot ??= this.snapshot()
      return
    }

    this.#dirty = false
    const value = this.#pendingSnapshot ?? this.snapshot()
    this.#pendingSnapshot = undefined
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
        if (this.#pendingSnapshot !== undefined) this.saveImmediately()
        else this.#schedule()
      }
    }

    this.onSave(response)
  }

  #schedule() {
    if (this.#saving || this.#timer) return
    this.#timer = setTimeout(() => this.saveImmediately(), this.delay)
  }
}
