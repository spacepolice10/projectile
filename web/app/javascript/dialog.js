const MOBILE_QUERY = "(width <= 40rem)"
const REDUCED_MOTION_QUERY = "(prefers-reduced-motion: reduce)"

const dialogStack = []
let nextDialogId = 0
let escapeListenerBound = false

export function isMobileViewport() {
  return window.matchMedia(MOBILE_QUERY).matches
}

export function prefersReducedMotion() {
  return window.matchMedia(REDUCED_MOTION_QUERY).matches
}

export function defaultDialogArea() {
  return document.getElementById("dialog_area") || document.querySelector(".dialog-area")
}

export function hasOpenDialog() {
  return dialogStack.some((entry) => entry.handle.isOpen())
}

export function closeTopDialog(options = {}) {
  for (let i = dialogStack.length - 1; i >= 0; i -= 1) {
    const entry = dialogStack[i]
    if (entry.handle.isOpen()) {
      entry.handle.close(options)
      return true
    }
  }
  return false
}

export function closeAllDialogs(options = {}) {
  [ ...dialogStack ].reverse().forEach((entry) => entry.handle.close(options))
}

export function openDialog(content, options = {}) {
  const targetArea = defaultDialogArea()
  if (!targetArea) return null

  bindGlobalEscape()
  targetArea.classList.add("dialog-area")

  const mobile = isMobileViewport()
  const requestedPosition = normalizePosition(options.position)
  const mobilePosition = options.mobilePosition ? normalizePosition(options.mobilePosition) : "bottom"
  const position = (mobile && requestedPosition === "side") ? mobilePosition : requestedPosition
  const isVertical = position !== "side"
  const halfSnap = position === "bottom" && normalizeBoolean(options.halfSnap ?? options.half_snap, false)
  const scrollPadding = normalizeBoolean(options.scrollPadding ?? options.scroll_padding, false)

  const snapSpec = resolveSnaps({ position, mobile, halfSnap, scrollPadding })

  const id = ++nextDialogId
  const timeline = `--dialog-${id}`
  const restoreFocus = options.restoreFocus !== undefined ? options.restoreFocus : document.activeElement

  const backdrop = document.createElement("div")
  backdrop.className = "dialog-backdrop"
  backdrop.dataset.dialogBackdrop = ""
  backdrop.dataset.dialogId = String(id)
  backdrop.setAttribute("aria-hidden", "true")
  backdrop.style.animationTimeline = timeline

  const scroller = document.createElement("div")
  scroller.className = "dialog-scroller"
  scroller.dataset.dialogScroller = ""
  scroller.dataset.dialogId = String(id)
  scroller.dataset.dialogPosition = position
  scroller.dataset.dialogHalfSnap = String(halfSnap)
  scroller.dataset.dialogScrollPadding = String(scrollPadding)
  if (snapSpec.maxCss) scroller.style.setProperty("--max", snapSpec.maxCss)

  const tracker = document.createElement("div")
  tracker.className = "dialog-tracker"
  tracker.dataset.dialogTracker = ""

  const markers = snapSpec.markers.map((pos) => {
    const marker = document.createElement("div")
    marker.className = "dialog-snap"
    if (isVertical) {
      marker.style.top = pos
    } else {
      marker.style.left = pos
    }
    return marker
  })
  markers.forEach((marker) => tracker.append(marker))

  const section = document.createElement("section")
  section.className = "dialog-section card"
  if (options.id) section.id = options.id
  if (options.className) {
    options.className.split(/\s+/).filter(Boolean).forEach((cls) => section.classList.add(cls))
  }
  section.setAttribute("role", options.role || "dialog")
  section.setAttribute("aria-modal", "true")
  if (options.label) section.setAttribute("aria-label", options.label)
  if (options.labelledBy) section.setAttribute("aria-labelledby", options.labelledBy)
  section.tabIndex = -1
  section.dataset.dialogSection = ""
  section.dataset.dialogId = String(id)
  section.dataset.dialogPosition = position
  section.dataset.dialogHalfSnap = String(halfSnap)
  section.dataset.dialogScrollPadding = String(scrollPadding)
  section.dataset.open = "true"
  if (options.dataset) {
    Object.entries(options.dataset).forEach(([ key, value ]) => {
      if (value !== undefined && value !== null) section.dataset[key] = String(value)
    })
  }
  if (options.stacking !== undefined && options.stacking !== null) {
    section.style.setProperty("--stacking", String(options.stacking))
  }
  section.style.viewTimeline = `${timeline} ${isVertical ? "block" : "inline"}`

  const showHandle = options.showHandle !== undefined ? Boolean(options.showHandle) : position === "bottom"
  if (showHandle) {
    const handleBar = document.createElement("div")
    handleBar.className = "dialog-handle"
    handleBar.setAttribute("aria-hidden", "true")
    section.append(handleBar)
  }

  let header = null
  if (options.header) {
    header = document.createElement("div")
    header.className = "dialog-header"
    appendContent(header, options.header)
    section.append(header)
  }

  const body = document.createElement("div")
  body.className = "dialog-body"
  body.dataset.dialogBody = ""
  section.append(body)

  scroller.append(tracker, section)

  let armed = false
  let closing = false
  let destroyed = false
  let openFrame = null
  let animFrame = null

  const ANIMATION_DURATION_MS = 200
  const getScrollPos = () => (isVertical ? scroller.scrollTop : scroller.scrollLeft)
  const setScrollPos = (pos) => {
    if (isVertical) {
      scroller.scrollTop = pos
    } else {
      scroller.scrollLeft = pos
    }
  }
  const isDismissedPos = () => getScrollPos() <= 2

  const cancelAnimation = () => {
    if (openFrame !== null) {
      cancelAnimationFrame(openFrame)
      openFrame = null
    }
    if (animFrame !== null) {
      cancelAnimationFrame(animFrame)
      animFrame = null
      scroller.style.removeProperty("scroll-snap-type")
    }
  }

  const animateScroll = (targetPos, { instant = false, onDone = null } = {}) => {
    cancelAnimation()

    const startPos = getScrollPos()
    const distance = targetPos - startPos

    if (instant || prefersReducedMotion() || Math.abs(distance) < 1) {
      setScrollPos(targetPos)
      onDone?.()
      return
    }

    scroller.style.scrollSnapType = "none"
    const startTime = performance.now()

    const step = (now) => {
      if (destroyed) return
      const t = Math.min(1, (now - startTime) / ANIMATION_DURATION_MS)
      const eased = 1 - ((1 - t) ** 3)
      setScrollPos(startPos + distance * eased)

      if (t < 1) {
        animFrame = requestAnimationFrame(step)
      } else {
        animFrame = null
        scroller.style.removeProperty("scroll-snap-type")
        onDone?.()
      }
    }

    animFrame = requestAnimationFrame(step)
  }

  const markerPos = (index) => {
    const marker = markers[index]
    if (!marker) return 0
    return isVertical ? marker.offsetTop : marker.offsetLeft
  }

  const destroy = () => {
    if (destroyed) return
    destroyed = true
    closing = true
    cancelAnimation()

    delete section.dataset.open
    backdrop.remove()
    scroller.remove()

    removeEntry(entry)
    syncArea(targetArea)

    options.onClose?.(handle)
    targetArea.dispatchEvent(new CustomEvent("dialog:close", {
      bubbles: true,
      detail: { id, handle },
    }))

    if (restoreFocus && restoreFocus instanceof HTMLElement && restoreFocus.isConnected) {
      const topEntry = dialogStack[dialogStack.length - 1]
      if (!topEntry || topEntry.section.contains(restoreFocus)) {
        restoreFocus.focus({ preventScroll: true })
      }
    }
  }

  const handle = {
    id,
    area: targetArea,
    backdrop,
    scroller,
    tracker,
    section,
    header,
    body,
    position,
    halfSnap,
    scrollPadding,
    isOpen: () => !destroyed && !closing,
    snapTo: (target, { instant = false } = {}) => {
      if (destroyed || closing) return
      const index = target === "full" ? markers.length - 1 : (target === "half" ? 1 : 0)
      animateScroll(markerPos(Math.min(index, markers.length - 1)), { instant })
    },
    close: ({ instant = false } = {}) => {
      if (destroyed) return

      closing = true
      delete section.dataset.open
      section.dataset.closing = "true"

      const skipAnimation = instant || prefersReducedMotion() || isDismissedPos() || scroller.clientHeight === 0
      animateScroll(0, { instant: skipAnimation, onDone: destroy })
    },
  }

  const resolvedContent = typeof content === "function" ? content(handle) : content
  appendContent(body, resolvedContent)

  const entry = { id, timeline, position, area: targetArea, backdrop, scroller, section, handle }

  targetArea.append(backdrop, scroller)
  dialogStack.push(entry)
  syncArea(targetArea)

  tracker.addEventListener("click", (event) => {
    if (event.target === tracker) {
      handle.close()
    }
  })

  const interruptAnimation = () => {
    if (animFrame !== null && !closing) cancelAnimation()
  }
  scroller.addEventListener("wheel", interruptAnimation, { passive: true })
  scroller.addEventListener("touchstart", interruptAnimation, { passive: true })

  scroller.addEventListener("scroll", () => {
    if (!isDismissedPos()) armed = true
  }, { passive: true })

  scroller.addEventListener("scrollend", () => {
    if (animFrame !== null) return
    if ((armed || closing) && isDismissedPos()) {
      destroy()
    }
  })

  const initialPos = markerPos(snapSpec.initialIndex)
  const instantOpen = Boolean(options.instant) || prefersReducedMotion()

  if (instantOpen) {
    animateScroll(initialPos, { instant: true })
    armed = true
    focusDialog(section, options)
  } else {
    openFrame = requestAnimationFrame(() => {
      openFrame = null
      if (destroyed || closing) return
      animateScroll(initialPos, {
        onDone: () => { armed = true },
      })
      focusDialog(section, options)
    })
  }

  return handle
}

function normalizeBoolean(value, fallback = false) {
  if (value === true || value === "true") return true
  if (value === false || value === "false") return false
  return fallback
}

function normalizePosition(value) {
  if (value === "side" || value === "center") return value
  return "bottom"
}

function resolveSnaps({ position, mobile, halfSnap, scrollPadding }) {
  if (position === "side") {
    return {
      maxCss: null,
      markers: [ "0px", "calc(var(--dialog-width) + var(--_dialog-edge-x))" ],
      initialIndex: 1,
    }
  }

  if (position === "center") {
    return {
      maxCss: null,
      markers: [ "0cqh", "100cqh" ],
      initialIndex: 1,
    }
  }

  if (scrollPadding) {
    if (halfSnap) {
      return {
        maxCss: "90cqh",
        markers: [ "0cqh", "50cqh", "90cqh" ],
        initialIndex: 1,
      }
    }

    const fullHeight = mobile ? "100cqh" : "90cqh"
    return {
      maxCss: fullHeight,
      markers: [ "0cqh", fullHeight ],
      initialIndex: 1,
    }
  }

  const paddedFull = "calc(100cqh - var(--_dialog-edge-top) - var(--_dialog-edge-bottom))"
  const maxHeight = (mobile && !halfSnap) ? paddedFull : `min(90cqh, ${paddedFull})`

  if (halfSnap) {
    return {
      maxCss: maxHeight,
      markers: [ "0cqh", "50cqh", "calc(var(--max) + var(--_dialog-edge-bottom))" ],
      initialIndex: 1,
    }
  }

  return {
    maxCss: maxHeight,
    markers: [ "0cqh", "calc(var(--max) + var(--_dialog-edge-bottom))" ],
    initialIndex: 1,
  }
}

function appendContent(container, content) {
  if (!content) return
  if (typeof content === "string") {
    container.innerHTML = content
  } else if (content instanceof HTMLTemplateElement) {
    container.append(content.content.cloneNode(true))
  } else if (content instanceof Node) {
    container.append(content)
  }
}

function focusDialog(section, options) {
  if (options.autoFocus === false) return
  const target = section.querySelector("[autofocus]") || section
  if (target instanceof HTMLElement) {
    target.focus({ preventScroll: true })
  }
}

function removeEntry(entry) {
  const idx = dialogStack.indexOf(entry)
  if (idx !== -1) dialogStack.splice(idx, 1)
}

function syncArea(area) {
  if (dialogStack.length > 0) {
    area.style.timelineScope = dialogStack.map((entry) => entry.timeline).join(", ")
    area.dataset.dialogCount = String(dialogStack.length)
  } else {
    area.style.removeProperty("timeline-scope")
    delete area.dataset.dialogCount
  }

  dialogStack.forEach((entry, index) => {
    const front = dialogStack.slice(index + 1)
    const { section, scroller } = entry

    section.dataset.stackIndex = String(index)
    scroller.inert = front.length > 0

    if (front.length > 0) {
      section.style.animationName = front.map(() => "dialog-stack").join(", ")
      section.style.animationTimeline = front.map((item) => item.timeline).join(", ")
      section.style.animationRange = front.map(() => "entry").join(", ")
      section.style.animationFillMode = front.map(() => "both").join(", ")
      section.style.animationTimingFunction = front.map(() => "linear").join(", ")
      section.style.animationComposition = "accumulate"
      section.dataset.hasDescendants = "true"
    } else {
      section.style.removeProperty("animation-name")
      section.style.removeProperty("animation-timeline")
      section.style.removeProperty("animation-range")
      section.style.removeProperty("animation-fill-mode")
      section.style.removeProperty("animation-timing-function")
      section.style.removeProperty("animation-composition")
      delete section.dataset.hasDescendants
    }
  })
}

function bindGlobalEscape() {
  if (escapeListenerBound) return
  escapeListenerBound = true

  document.addEventListener("keydown", (event) => {
    if (event.key !== "Escape" || event.defaultPrevented) return
    if (closeTopDialog()) {
      event.preventDefault()
    }
  })
}
