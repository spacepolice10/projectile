import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [ "dialog", "backdrop", "frame", "template" ]

  connect() {
    document.addEventListener("click", this.#interceptClick, { capture: true })
  }

  open() {
    this.#cancelClear()
    document.getElementById("tabbar_dialog")?.close()

    const kind = this.frameTarget.querySelector("[data-composer-kind]")?.dataset.composerKind
    if (kind) {
      this.dialogTarget.dataset.composerKind = kind
    } else {
      delete this.dialogTarget.dataset.composerKind
    }

    this.backdropTarget.hidden = false
    if (!this.dialogTarget.open) {
      this.dialogTarget.show()
    }

    this.#focusEditor()
  }

  openTask(event) {
    if (this.#shouldIgnoreHotkey(event)) return
    event.preventDefault()
    this.openKind("task")
  }

  openNote(event) {
    if (this.#shouldIgnoreHotkey(event)) return
    event.preventDefault()
    this.openKind("note")
  }

  openKind(kind, projectId = null) {
    const template = this.templateTargets.find((el) => el.dataset.composerKind === kind)
    if (!template) return false

    this.#cancelClear()
    this.frameTarget.removeAttribute("src")
    this.frameTarget.replaceChildren(template.content.cloneNode(true))

    const csrfToken = document.querySelector('meta[name="csrf-token"]')?.content
    const tokenInput = this.frameTarget.querySelector('input[name="authenticity_token"]')
    if (csrfToken && tokenInput) {
      tokenInput.value = csrfToken
    }

    if (projectId) {
      const picker = this.frameTarget.querySelector("[data-controller~='project-picker']")
      if (picker) {
        picker.dataset.projectPickerSelectedIdValue = projectId
      } else {
        const select = this.frameTarget.querySelector('select[name="project_id"]')
        const option = select?.querySelector(`option[value="${CSS.escape(projectId)}"]`)
        if (option) select.value = projectId
      }
    }

    this.open()
    return true
  }

  close(event) {
    if (!this.dialogTarget.open) return

    event?.preventDefault()
    this.dialogTarget.close()
    this.reset()
  }

  handleSubmitEnd(event) {
    if (!event.detail.success) return
    if (event.target.dataset.composerCloseOnSubmit === "true") {
      this.close()
    }
  }

  reset() {
    this.backdropTarget.hidden = true
    this.#cancelClear()
    const delay = window.matchMedia("(prefers-reduced-motion: reduce)").matches ? 0 : 140
    this.clearTimeout = window.setTimeout(() => {
      if (this.dialogTarget.open) return
      delete this.dialogTarget.dataset.composerKind
      this.frameTarget.removeAttribute("src")
      this.frameTarget.innerHTML = ""
    }, delay)
  }

  disconnect() {
    document.removeEventListener("click", this.#interceptClick, { capture: true })
    this.#cancelClear()
    if (this.dialogTarget.open) this.dialogTarget.close()
  }

  #interceptClick = (event) => {
    if (event.defaultPrevented || event.button !== 0) return
    if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return

    const trigger = event.target.closest("[data-composer-open]")
    if (!trigger) return

    const kind = trigger.dataset.composerOpen
    const projectId = trigger.dataset.composerProjectId || null
    if (!this.openKind(kind, projectId)) return

    event.preventDefault()
  }

  #cancelClear() {
    if (!this.clearTimeout) return
    window.clearTimeout(this.clearTimeout)
    this.clearTimeout = null
  }

  #focusEditor() {
    requestAnimationFrame(() => {
      const target = this.frameTarget.querySelector(".lexxy-editor__content, [autofocus]")
      target?.focus()
    })
  }

  #shouldIgnoreHotkey(event) {
    return event.defaultPrevented ||
      event.target.closest("input, textarea, [contenteditable], lexxy-editor, .lexxy-editor__content")
  }
}
