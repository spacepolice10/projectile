import { Controller } from "@hotwired/stimulus"
import { defaultDialogArea, isMobileViewport, openDialog } from "dialog"
import { deadlineDates } from "helpers/deadline_dates"
import { navigateCombobox } from "helpers/combobox"

const fullDateLabel = new Intl.DateTimeFormat("en", {
  weekday: "short",
  month: "long",
  day: "numeric",
  year: "numeric",
  timeZone: "UTC",
})

const shortDateLabel = new Intl.DateTimeFormat("en", {
  month: "short",
  day: "numeric",
  timeZone: "UTC",
})

const shortDateWithYearLabel = new Intl.DateTimeFormat("en", {
  month: "short",
  day: "numeric",
  year: "numeric",
  timeZone: "UTC",
})

export default class extends Controller {
  static targets = [ "trigger", "dialogTemplate", "input", "label" ]
  static values = {
    today: String,
    mode: { type: String, default: "patch" },
    compact: { type: Boolean, default: false },
    placeholder: { type: String, default: "Add deadline" },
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

    if (clearItem && this.hasInputTarget) {
      clearItem.hidden = !this.inputTarget.value
    }

    const search = () => {
      const query = textfield.value.trim()
      const dates = deadlineDates(query, this.todayValue)
      defaults.hidden = !!query
      results.hidden = !query
      hint.hidden = !query || dates.length > 0
      results.replaceChildren(...dates.map((date) => {
        const item = itemTemplate.content.firstElementChild.cloneNode(true)
        item.querySelector("button").value = date
        item.querySelector("[data-date-label]").textContent = fullDateLabel.format(new Date(`${date}T00:00:00Z`))
        return item
      }))
    }

    textfield.addEventListener("input", search)

    if (this.modeValue === "field") {
      container.addEventListener("click", (event) => {
        const button = event.target.closest("button.picker--item")
        if (!button) return
        event.preventDefault()
        this.#applyDeadline(button.value || "")
        this.close()
      })
    } else if (container.tagName === "FORM") {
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
      className: "picker-dialog deadline-picker-dialog",
      position: "bottom",
      label: "Deadline",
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

  #applyDeadline(isoDate) {
    if (this.hasInputTarget) this.inputTarget.value = isoDate
    if (!this.hasLabelTarget) return

    if (!isoDate) {
      this.labelTarget.textContent = this.placeholderValue
      this.labelTarget.classList.add("picker-trigger-placeholder")
      this.labelTarget.removeAttribute("datetime")
      return
    }

    this.labelTarget.textContent = this.#formatLabel(isoDate)
    this.labelTarget.classList.remove("picker-trigger-placeholder")
  }

  #formatLabel(isoDate) {
    if (!this.compactValue) {
      return fullDateLabel.format(new Date(`${isoDate}T00:00:00Z`))
    }

    if (isoDate === this.todayValue) return "Today"
    const todayDate = new Date(`${this.todayValue}T00:00:00Z`)
    const tomorrow = new Date(todayDate)
    tomorrow.setUTCDate(tomorrow.getUTCDate() + 1)
    if (isoDate === tomorrow.toISOString().slice(0, 10)) return "Tomorrow"

    const date = new Date(`${isoDate}T00:00:00Z`)
    if (date.getUTCFullYear() === todayDate.getUTCFullYear()) {
      return shortDateLabel.format(date)
    }
    return shortDateWithYearLabel.format(date)
  }
}
