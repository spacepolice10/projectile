import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [ "input", "preview", "hint", "shortcut" ]
  static values = { maxBytes: Number }

  connect() {
    if (this.hasShortcutTarget) {
      const mac = /Mac|iPhone|iPad|iPod/.test(navigator.userAgent)
      this.shortcutTarget.innerHTML = mac ? "<kbd>⌘</kbd><kbd>V</kbd>" : "<kbd>Ctrl</kbd>+<kbd>V</kbd>"
    }
  }

  preview() {
    const file = this.inputTarget.files?.[0]
    if (!file) return

    this.#applyFile(file, file.name || "Selected image", false)
  }

  paste(event) {
    if (event.target.closest("lexxy-editor")) return

    const file = this.#extractImage(event.clipboardData)
    if (!file) return

    event.preventDefault()
    this.#applyFile(file, "Pasted image", true)
  }

  async pasteShortcut(event) {
    if (event.defaultPrevented || !event.shiftKey || !(event.metaKey || event.ctrlKey)) return
    if (event.key.toLowerCase() !== "v") return
    if (event.target.closest("input, textarea, lexxy-editor, [contenteditable]")) return
    if (!navigator.clipboard?.read) return

    try {
      const items = await navigator.clipboard.read()
      for (const item of items) {
        const type = item.types.find((candidate) => this.#acceptedTypes.includes(candidate))
        if (!type) continue

        const blob = await item.getType(type)
        const extension = type.split("/")[1] || "png"
        const file = new File([ blob ], `pasted-image.${extension}`, { type })
        this.#applyFile(file, "Pasted image", true)
        return
      }
    } catch {
      return
    }
  }

  disconnect() {
    this.#revokeObjectUrl()
  }

  get #acceptedTypes() {
    return (this.inputTarget.accept || "")
      .split(",")
      .map((type) => type.trim())
      .filter(Boolean)
  }

  #extractImage(clipboardData) {
    if (!clipboardData) return null

    const accepted = this.#acceptedTypes
    for (const item of clipboardData.items || []) {
      if (item.kind === "file" && accepted.includes(item.type)) {
        return item.getAsFile()
      }
    }

    for (const file of clipboardData.files || []) {
      if (accepted.includes(file.type)) return file
    }

    return null
  }

  #applyFile(file, summary, assignToInput) {
    if (!this.#acceptedTypes.includes(file.type)) return

    if (this.hasMaxBytesValue && file.size > this.maxBytesValue) {
      if (this.hasHintTarget) {
        this.hintTarget.textContent = "Image must be smaller than 5 MB."
      }
      return
    }

    if (assignToInput) {
      const transfer = new DataTransfer()
      transfer.items.add(file)
      this.inputTarget.files = transfer.files
    }

    this.#revokeObjectUrl()
    this.objectUrl = URL.createObjectURL(file)

    const img = document.createElement("img")
    img.src = this.objectUrl
    img.alt = ""
    img.className = "avatar"
    this.previewTarget.replaceChildren(img)

    if (this.hasHintTarget) {
      this.hintTarget.textContent = `${summary} — save to apply.`
    }
  }

  #revokeObjectUrl() {
    if (!this.objectUrl) return
    URL.revokeObjectURL(this.objectUrl)
    this.objectUrl = null
  }
}
