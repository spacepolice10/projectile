import { Controller } from "@hotwired/stimulus"
import { defaultDialogArea, isMobileViewport, openDialog } from "dialog"
import { repeatSuggestions } from "helpers/repeat_rules"
import { navigateCombobox } from "helpers/combobox"

export default class extends Controller {
  static targets = [ "trigger", "dialogTemplate" ]
  static values = {
    anchor: String,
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
    const form = fragment.firstElementChild
    if (!form) return

    const textfield = form.querySelector("[data-picker-textfield]")
    const defaults = form.querySelector("[data-picker-defaults]")
    const results = form.querySelector("[data-picker-results]")
    const hint = form.querySelector("[data-picker-hint]")
    const itemTemplate = form.querySelector("[data-picker-item-template]")

    const search = () => {
      const query = textfield.value.trim()
      const options = repeatSuggestions(query, this.anchorValue)
      defaults.hidden = !!query
      results.hidden = !query
      hint.hidden = !query || options.length > 0
      results.replaceChildren(...options.map(({ value, label }) => {
        const item = itemTemplate.content.firstElementChild.cloneNode(true)
        item.querySelector("button").value = value
        item.querySelector("[data-repeat-label]").textContent = label
        return item
      }))
    }

    textfield.addEventListener("input", search)
    form.addEventListener("turbo:submit-end", () => this.close())

    const mobile = isMobileViewport()
    const snaps = mobile ? null : [ 0.5 ]
    const initial = mobile ? null : 0.5

    if (this.hasTriggerTarget) {
      this.triggerTarget.setAttribute("aria-expanded", "true")
    }

    this.sheet = openDialog(defaultDialogArea(), form, snaps, initial, {
      id: this.dialogIdValue || undefined,
      className: "picker-dialog repeat-picker-dialog",
      position: "bottom",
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
    const buttons = [ ...list.querySelectorAll("button") ]

    if (event.key === "Enter" && event.target === textfield) {
      event.preventDefault()
      if (buttons[0]) buttons[0].form.requestSubmit(buttons[0])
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
}
