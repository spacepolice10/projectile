import {
  insertHTMLFragment,
  parseHTMLFragment,
  keepScroll,
  trimChildren,
} from "helpers/html_helpers"

const MAX_MESSAGES = 300
const MAX_MESSAGES_LEEWAY = 20

class ScrollTracker {
  #listContainer
  #callback
  #intersectionObserver
  #mutationObserver
  #firstChildWasHidden

  constructor(listContainer, scrollContainer, callback) {
    this.#listContainer = listContainer
    this.#callback = callback
    this.#intersectionObserver = new IntersectionObserver(this.#handleIntersection.bind(this), { root: scrollContainer })
    this.#mutationObserver = new MutationObserver(this.#childrenChanged.bind(this))
  }

  connect() {
    this.#mutationObserver.observe(this.#listContainer, { childList: true })
    this.#childrenChanged()
  }

  disconnect() {
    this.#intersectionObserver.disconnect()
    this.#mutationObserver.disconnect()
  }

  #childrenChanged() {
    this.#intersectionObserver.disconnect()

    if (this.#listContainer.firstElementChild) {
      this.#firstChildWasHidden = false

      this.#intersectionObserver.observe(this.#listContainer.firstElementChild)
      this.#intersectionObserver.observe(this.#listContainer.lastElementChild)
    }
  }

  #handleIntersection(entries) {
    for (const entry of entries) {
      // Avoid triggering before-pagination when a newly prepended first child
      // fires intersection before scroll position is restored.
      const isFirst = entry.target === this.#listContainer.firstElementChild
      const significantReveal = (isFirst && this.#firstChildWasHidden) || !isFirst

      if (entry.isIntersecting) {
        if (significantReveal) {
          this.#callback(entry.target)
        }
      } else if (isFirst) {
        this.#firstChildWasHidden = true
      }
    }
  }
}

export default class MessagePaginator {
  #listContainer
  #scrollContainer
  #url
  #allContentViewedCallback
  #scrollTracker
  #upToDate = true
  #reachedBeginning = false
  #loadingBefore = false
  #loadingAfter = false

  constructor(listContainer, scrollContainer, url, allContentViewedCallback) {
    this.#listContainer = listContainer
    this.#scrollContainer = scrollContainer
    this.#url = url
    this.#allContentViewedCallback = allContentViewedCallback
    this.#scrollTracker = new ScrollTracker(listContainer, scrollContainer, this.#messageBecameVisible.bind(this))
  }

  monitor() {
    this.#scrollTracker.connect()
  }

  disconnect() {
    this.#scrollTracker.disconnect()
  }

  get upToDate() {
    return this.#upToDate
  }

  set upToDate(value) {
    this.#upToDate = value
  }

  async resetToLastPage() {
    this.upToDate = true
    this.#reachedBeginning = false
    await this.#showLastPage()
  }

  trimExcessMessages(top) {
    const overage = this.#listContainer.children.length - MAX_MESSAGES
    if (overage > MAX_MESSAGES_LEEWAY) {
      trimChildren(overage, this.#listContainer, this.#scrollContainer, top)
      if (top) {
        this.#reachedBeginning = false
      } else {
        this.upToDate = false
      }
    }
  }

  #messageBecameVisible(element) {
    const messageId = element.dataset.messageId
    const firstMessage = element === this.#listContainer.firstElementChild
    const lastMessage = element === this.#listContainer.lastElementChild

    if (!messageId) return

    if (firstMessage && !this.#reachedBeginning) {
      this.#addPage({ before: messageId }, true)
    }
    if (lastMessage && !this.upToDate) {
      this.#addPage({ after: messageId }, false)
    }
    if (lastMessage && this.upToDate) {
      this.#allContentViewedCallback?.()
    }
  }

  async #showLastPage() {
    const resp = await this.#fetchPage({ fragment: "1" })
    if (resp.status === 200) {
      const page = parseHTMLFragment(await resp.text())
      this.#listContainer.replaceChildren(page)
    }
  }

  async #addPage(params, top) {
    if (top) {
      if (this.#loadingBefore) return
      this.#loadingBefore = true
    } else {
      if (this.#loadingAfter) return
      this.#loadingAfter = true
    }

    try {
      const resp = await this.#fetchPage(params)

      if (resp.status === 204) {
        if (top) {
          this.#reachedBeginning = true
        } else {
          this.upToDate = true
          this.#allContentViewedCallback?.()
        }
        return
      }

      if (resp.status === 200) {
        const page = parseHTMLFragment(await resp.text())

        await keepScroll(this.#scrollContainer, top, () => {
          for (const message of page.querySelectorAll("[data-message-id]")) {
            if (message.id) {
              this.#listContainer.querySelector(`#${CSS.escape(message.id)}`)?.remove()
            }
          }

          insertHTMLFragment(page, this.#listContainer, top)
        })

        this.trimExcessMessages(!top)
      }
    } finally {
      if (top) {
        this.#loadingBefore = false
      } else {
        this.#loadingAfter = false
      }
    }
  }

  async #fetchPage(params) {
    const url = new URL(this.#url, window.location.origin)
    for (const [ key, value ] of Object.entries(params)) {
      url.searchParams.set(key, value)
    }

    return fetch(url, {
      headers: { Accept: "text/html" },
      credentials: "same-origin",
    })
  }
}
