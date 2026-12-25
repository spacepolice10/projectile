import { Controller } from "@hotwired/stimulus"
import { defaultDialogArea, isMobileViewport, openDialog } from "dialog"
import { navigateCombobox } from "helpers/combobox"

export default class extends Controller {
  static targets = [ "trigger", "triggerAvatar", "triggerName", "dialogTemplate", "input" ]
  static values = {
    selectedId: String,
    mode: { type: String, default: "field" },
    dialogId: String,
    label: { type: String, default: "Project" }
  }

  sheet = null

  connect() {
    if (this.modeValue === "field" && this.hasSelectedIdValue && this.selectedIdValue) {
      this.#applySelection(this.selectedIdValue)
    }
  }

  disconnect() {
    this.sheet?.close({ instant: true })
    this.sheet = null
  }

  open() {
    if (!this.hasDialogTemplateTarget) return
    if (this.sheet?.isOpen()) {
      this.close()
      return
    }

    const fragment = this.dialogTemplateTarget.content.cloneNode(true)
    const container = fragment.firstElementChild
    if (!container) return

    const textfield = container.querySelector("[data-picker-textfield]")
    const list = container.querySelector("[data-picker-list]")
    const hint = container.querySelector("[data-picker-hint]")

    this.#syncSelectedButtons(list, this.selectedIdValue)

    const filter = () => {
      const query = textfield.value.trim().toLowerCase()
      let visibleCount = 0

      for (const item of list.querySelectorAll("li")) {
        const button = item.querySelector("button")
        const matches = !query || (button?.dataset.searchText || "").includes(query)
        item.hidden = !matches
        if (matches) visibleCount += 1
      }

      hint.hidden = visibleCount > 0
    }

    textfield.addEventListener("input", filter)

    list.addEventListener("click", (event) => {
      const button = event.target.closest("button[data-project-id]")
      if (!button) return

      if (this.modeValue === "patch") {
        if (button.dataset.projectId === this.selectedIdValue) {
          event.preventDefault()
          this.close()
        }
      } else {
        this.#applySelection(button.dataset.projectId)
        this.close()
      }
    })

    if (container.tagName === "FORM") {
      container.addEventListener("turbo:submit-end", () => this.close())
    }

    const mobile = isMobileViewport()
    const snaps = mobile ? null : [ 0.5 ]
    const initial = mobile ? null : 0.5

    if (this.hasTriggerTarget) {
      this.triggerTarget.setAttribute("aria-expanded", "true")
    }

    this.sheet = openDialog(defaultDialogArea(), container, snaps, initial, {
      id: this.dialogIdValue || undefined,
      className: "picker-dialog project-picker-dialog",
      position: "bottom",
      label: this.labelValue,
      restoreFocus: this.hasTriggerTarget ? this.triggerTarget : undefined,
      autoFocus: false,
      onClose: (handle) => {
        if (this.sheet === handle) this.sheet = null
        if (this.hasTriggerTarget) {
          this.triggerTarget.setAttribute("aria-expanded", "false")
        }
      },
    })

    if (!this.sheet) return

    this.sheet.section.addEventListener("keydown", (event) => {
      this.#navigate(event, textfield, list, filter)
    })

    textfield.focus({ preventScroll: true })
  }

  close() {
    this.sheet?.close()
  }

  #navigate(event, textfield, list, filter) {
    if (event.isComposing || event.altKey || event.ctrlKey || event.metaKey || event.shiftKey) return
    const buttons = [ ...list.querySelectorAll("li:not([hidden]) button") ]

    if (event.key === "Enter" && event.target === textfield) {
      event.preventDefault()
      if (buttons[0]) {
        if (this.modeValue === "patch") {
          if (buttons[0].dataset.projectId === this.selectedIdValue) {
            this.close()
          } else {
            buttons[0].form.requestSubmit(buttons[0])
          }
        } else {
          buttons[0].click()
        }
      }
    } else if ([ "ArrowDown", "ArrowUp" ].includes(event.key)) {
      event.preventDefault()
      const direction = event.key === "ArrowDown" ? "down" : "up"
      const index = navigateCombobox(buttons.indexOf(event.target), direction, buttons.length)
      const target = buttons[index] || textfield
      target.focus({ preventScroll: true })
    } else if (event.key === "Escape") {
      event.preventDefault()
      event.stopPropagation()
      if (textfield.value.trim()) {
        textfield.value = ""
        filter()
        textfield.focus({ preventScroll: true })
      } else {
        this.close()
      }
    }
  }

  #applySelection(id) {
    if (!this.hasDialogTemplateTarget) return
    const buttons = [ ...this.dialogTemplateTarget.content.querySelectorAll("button[data-project-id]") ]
    const selected = buttons.find((button) => button.dataset.projectId === String(id))
    if (!selected) return

    this.selectedIdValue = String(id)
    if (this.hasInputTarget) this.inputTarget.value = String(id)

    const name = selected.querySelector(".project-picker-name")?.textContent
    if (this.hasTriggerNameTarget && name !== undefined) {
      this.triggerNameTarget.textContent = name
    }

    const avatar = selected.querySelector(".project-picker-avatar")
    if (this.hasTriggerAvatarTarget && avatar) {
      this.triggerAvatarTarget.replaceChildren(...[ ...avatar.childNodes ].map((node) => node.cloneNode(true)))
    }
  }

  #syncSelectedButtons(list, selectedId) {
    for (const button of list.querySelectorAll("button[data-project-id]")) {
      const isSelected = button.dataset.projectId === String(selectedId)
      button.setAttribute("aria-pressed", String(isSelected))
      const check = button.querySelector(".project-picker-check")
      if (check) check.hidden = !isSelected
    }
  }
}
