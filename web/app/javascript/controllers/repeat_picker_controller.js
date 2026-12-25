import { Controller } from "@hotwired/stimulus"
import { openDialog } from "dialog"
import { repeatPresets, repeatSuggestions } from "helpers/repeat_rules"
import { navigateCombobox } from "helpers/combobox"

export default class extends Controller {
  static targets = [ "trigger", "dialogTemplate", "input", "label" ]
  static values = {
    anchor: String,
    mode: { type: String, default: "patch" },
    placeholder: { type: String, default: "Add repeat" },
    dialogId: String
  }

  sheet = null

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
    const defaults = container.querySelector("[data-picker-defaults]")
    const results = container.querySelector("[data-picker-results]")
    const hint = container.querySelector("[data-picker-hint]")
    const itemTemplate = container.querySelector("[data-picker-item-template]")
    const clearItem = container.querySelector("[data-picker-clear]")

    const deadlineInput = this.element.closest("form")?.querySelector('input[name="task[deadline]"]')
    const anchor = deadlineInput?.value || this.anchorValue

    if (clearItem && this.hasInputTarget) {
      clearItem.hidden = !this.inputTarget.value
    }

    const presets = repeatPresets(anchor)
    const defaultButtons = defaults.querySelectorAll("li:not([data-picker-clear]) button.picker--item")
    presets.forEach((preset, index) => {
      const button = defaultButtons[index]
      if (!button) return
      button.value = preset.value
      button.dataset.repeatLabel = preset.label
      const meta = button.querySelector(".picker--item-meta")
      if (meta) meta.textContent = preset.meta
    })

    const search = () => {
      const query = textfield.value.trim()
      const options = repeatSuggestions(query, anchor)
      defaults.hidden = !!query
      results.hidden = !query
      hint.hidden = !query || options.length > 0
      results.replaceChildren(...options.map(({ value, label }) => {
        const item = itemTemplate.content.firstElementChild.cloneNode(true)
        const button = item.querySelector("button")
        button.value = value
        button.dataset.repeatLabel = label
        item.querySelector("[data-repeat-label]").textContent = label
        return item
      }))
    }

    textfield.addEventListener("input", search)

    if (this.modeValue === "field") {
      container.addEventListener("click", (event) => {
        const button = event.target.closest("button.picker--item")
        if (!button) return
        event.preventDefault()
        this.#applyRepeat(button.value || "", button.dataset.repeatLabel || "")
        this.close()
      })
    } else if (container.tagName === "FORM") {
      container.addEventListener("turbo:submit-end", () => this.close())
    }

    if (this.hasTriggerTarget) {
      this.triggerTarget.setAttribute("aria-expanded", "true")
    }

    this.sheet = openDialog(container, {
      id: this.dialogIdValue || undefined,
      className: "picker-dialog repeat-picker-dialog",
      position: "side",
      halfSnap: true,
      label: "Repeat",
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
      this.#navigate(event, textfield, defaults, results, search)
    })

    textfield.focus({ preventScroll: true })
  }

  close() {
    this.sheet?.close()
  }

  #navigate(event, textfield, defaults, results, search) {
    if (event.isComposing || event.altKey || event.ctrlKey || event.metaKey || event.shiftKey) return
    const list = defaults.hidden ? results : defaults
    const buttons = [ ...list.querySelectorAll("li:not([hidden]) button") ]

    if (event.key === "Enter" && event.target === textfield) {
      event.preventDefault()
      if (buttons[0]) {
        if (this.modeValue === "field") {
          buttons[0].click()
        } else {
          buttons[0].form.requestSubmit(buttons[0])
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
        search()
        textfield.focus({ preventScroll: true })
      } else {
        this.close()
      }
    }
  }

  #applyRepeat(value, label) {
    if (this.hasInputTarget) this.inputTarget.value = value
    if (!this.hasLabelTarget) return

    if (!value) {
      this.labelTarget.textContent = this.placeholderValue
      this.labelTarget.classList.add("picker-trigger-placeholder")
      return
    }

    this.labelTarget.textContent = label
    this.labelTarget.classList.remove("picker-trigger-placeholder")
  }
}
