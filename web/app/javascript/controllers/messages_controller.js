import { Controller } from "@hotwired/stimulus"
import MessagePaginator from "models/message_paginator"
import ScrollManager from "models/scroll_manager"

export default class extends Controller {
  static targets = [ "scroll", "messages", "message" ]
  static values = { pageUrl: String, currentUserId: Number }

  #paginator
  #scrollManager
  #heldMessages = []
  #forceNextScroll = false

  connect() {
    this.#paginator = new MessagePaginator(
      this.messagesTarget,
      this.scrollTarget,
      this.pageUrlValue,
      this.#allContentViewed.bind(this)
    )
    this.#scrollManager = new ScrollManager(this.scrollTarget)

    this.#scrollManager.autoscroll(true)
    this.#paginator.monitor()
  }

  disconnect() {
    this.#paginator?.disconnect()
  }

  messageTargetConnected(target) {
    if (!this.hasCurrentUserIdValue) return

    if (Number(target.dataset.userId) === this.currentUserIdValue) {
      target.dataset.me = "true"
    } else {
      delete target.dataset.me
    }

    for (const mention of target.querySelectorAll(".mention[data-user-id]")) {
      if (Number(mention.dataset.userId) === this.currentUserIdValue) {
        mention.dataset.me = "true"
      } else {
        delete mention.dataset.me
      }
    }
  }

  beforeStreamRender(event) {
    const stream = event.detail.newStream
    const target = stream.getAttribute("target")

    if (target === this.messagesTarget.id) {
      const render = event.detail.render

      if (this.#paginator.upToDate) {
        event.detail.render = async (streamElement) => {
          const forceScroll = this.#forceNextScroll
          this.#forceNextScroll = false

          const messageIds = this.#messageIdsIn(streamElement)
          if (messageIds.length > 0 && messageIds.every((id) => this.messagesTarget.querySelector(`#${CSS.escape(id)}`))) {
            if (forceScroll) this.#scrollManager.autoscroll(true)
            return
          }

          await this.#scrollManager.autoscroll(forceScroll, async () => {
            await render(streamElement)
            await new Promise((resolve) => setTimeout(resolve, 0))

            this.#positionLastMessage()
            if (this.#paginator.upToDate) this.#positionMessages(messageIds)
            this.#paginator.trimExcessMessages(true)
          })
        }
      } else {
        this.#heldMessages.push(stream.templateContent)
        event.detail.render = () => {}
      }
    } else if (stream.action === "remove") {
      this.#removeFromHeldMessages(target)
    }
  }

  async prepareForSend() {
    this.#forceNextScroll = true
    await this.#ensureUpToDate()
  }

  scrollToLatest() {
    this.#scrollManager.autoscroll(true)
  }

  #allContentViewed() {
    this.#appendHeldMessages()
  }

  async #ensureUpToDate() {
    if (!this.#paginator.upToDate) {
      await this.#paginator.resetToLastPage()
      this.#appendHeldMessages()
    }
  }

  #appendHeldMessages() {
    const end = Math.max(0, ...Array.from(this.messagesTarget.children, (element) => this.#sortValue(element)))
    const messages = this.#heldMessages.splice(0).flatMap((fragment) => Array.from(fragment.querySelectorAll("[data-message-id]")))

    for (const message of messages.sort((a, b) => this.#sortValue(a) - this.#sortValue(b))) {
      if (this.#sortValue(message) >= end && !document.getElementById(message.id)) {
        this.messagesTarget.append(message)
      }
    }
  }

  #removeFromHeldMessages(id) {
    for (const fragment of this.#heldMessages) {
      fragment.getElementById(id)?.remove()
    }
  }

  get #lastMessage() {
    return this.messagesTarget.children[this.messagesTarget.children.length - 1]
  }

  #positionLastMessage() {
    const last = this.#lastMessage
    if (!last) return

    const followingMessage = this.#followingMessage(last)
    if (followingMessage) {
      followingMessage.before(last)
    }
  }

  #messageIdsIn(streamElement) {
    return Array.from(streamElement.templateContent.querySelectorAll("[data-message-id]"), (message) => message.id).filter(Boolean)
  }

  #positionMessages(ids) {
    for (const id of ids) {
      const message = document.getElementById(id)
      if (message?.parentElement === this.messagesTarget) {
        this.#followingMessage(message)?.before(message)
      }
    }
  }

  #followingMessage(message) {
    const messageSortValue = this.#sortValue(message)
    let followingMessage = null
    let previousMessage = message.previousElementSibling

    while (previousMessage && messageSortValue < this.#sortValue(previousMessage)) {
      followingMessage = previousMessage
      previousMessage = previousMessage.previousElementSibling
    }

    return followingMessage
  }

  #sortValue(node) {
    return (node && parseInt(node.dataset.sortValue, 10)) || 0
  }
}
