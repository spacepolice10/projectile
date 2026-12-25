import { Controller } from "@hotwired/stimulus"
import { closeAllDialogs, defaultDialogArea, isMobileViewport, openDialog } from "dialog"

export default class extends Controller {
  static targets = [ "template" ]

  sheet = null

  connect() {
    document.addEventListener("click", this.#interceptClick, { capture: true })
  }

  disconnect() {
    document.removeEventListener("click", this.#interceptClick, { capture: true })
    this.sheet?.close({ instant: true })
    this.sheet = null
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

    const sidebarArea = document.querySelector("[data-dialog-area='sidebar']")
    if (sidebarArea) closeAllDialogs(sidebarArea, { instant: true })

    if (this.sheet?.isOpen()) {
      this.sheet.close({ instant: true })
    }

    const frame = document.createElement("turbo-frame")
    frame.id = "composer_dialog_frame"
    frame.replaceChildren(template.content.cloneNode(true))

    const csrfToken = document.querySelector('meta[name="csrf-token"]')?.content
    const tokenInput = frame.querySelector('input[name="authenticity_token"]')
    if (csrfToken && tokenInput) {
      tokenInput.value = csrfToken
    }

    if (projectId) {
      const picker = frame.querySelector("[data-controller~='project-picker']")
      if (picker) {
        picker.dataset.projectPickerSelectedIdValue = projectId
      } else {
        const select = frame.querySelector('select[name="project_id"]')
        const option = select?.querySelector(`option[value="${CSS.escape(projectId)}"]`)
        if (option) select.value = projectId
      }
    }

    const mobile = isMobileViewport()
    const desktopRatio = kind === "note" ? 0.75 : 0.45
    const snaps = mobile ? null : [ desktopRatio ]
    const initial = mobile ? null : desktopRatio

    this.sheet = openDialog(defaultDialogArea(), frame, snaps, initial, {
      id: "composer_dialog",
      className: "composer-dialog",
      position: "bottom",
      label: "Composer",
      dataset: { composerKind: kind },
      autoFocus: false,
      onClose: (handle) => {
        if (this.sheet === handle) this.sheet = null
      },
    })

    this.#focusEditor(frame)
    return true
  }

  close(event) {
    if (!this.sheet?.isOpen()) return

    event?.preventDefault()
    const instant = event?.type === "turbo:before-cache"
    this.sheet.close({ instant })
  }

  handleSubmitEnd(event) {
    if (!event.detail.success) return
    if (event.target.dataset.composerCloseOnSubmit === "true") {
      this.close()
    }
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

  #focusEditor(container) {
    requestAnimationFrame(() => {
      const target = container.querySelector(".lexxy-editor__content, [autofocus]")
      target?.focus({ preventScroll: true })
    })
  }

  #shouldIgnoreHotkey(event) {
    return event.defaultPrevented ||
      event.target.closest("input, textarea, [contenteditable], lexxy-editor, .lexxy-editor__content")
  }
}
