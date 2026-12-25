const MOBILE_QUERY = "(width <= 40rem)"
const REDUCED_MOTION_QUERY = "(prefers-reduced-motion: reduce)"

const areaStacks = new WeakMap()
const globalStack = []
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

export function hasOpenDialog(area = null) {
  if (area) {
    const resolved = resolveArea(area)
    return (areaStacks.get(resolved) || []).some((entry) => entry.handle.isOpen())
  }
  return globalStack.some((entry) => entry.handle.isOpen())
}

export function closeTopDialog(area = null, options = {}) {
  const stack = area ? (areaStacks.get(resolveArea(area)) || []) : globalStack
  for (let i = stack.length - 1; i >= 0; i -= 1) {
    const entry = stack[i]
    if (entry.handle.isOpen()) {
      entry.handle.close(options)
      return true
    }
  }
  return false
}

export function closeAllDialogs(area = null, options = {}) {
  const stack = area ? [ ...(areaStacks.get(resolveArea(area)) || []) ] : [ ...globalStack ]
  stack.reverse().forEach((entry) => entry.handle.close(options))
}

export function openDialog(area, content, snaps = null, initial = null, options = {}) {
  const targetArea = resolveArea(area)
  if (!targetArea) return null

  bindGlobalEscape()
  targetArea.classList.add("dialog-area")

  const mobile = isMobileViewport()
  const requestedPosition = normalizePosition(options.position)
  const responsive = options.responsive !== false
  const position = (mobile && responsive && requestedPosition !== "bottom") ? "bottom" : requestedPosition
  const isVertical = position === "bottom"

  const resolved = resolveSnaps({
    position,
    mobile,
    responsive,
    snaps,
    initial,
    maxSize: options.maxSize,
  })

  const id = ++nextDialogId
  const timeline = `--dialog-${id}`
  const restoreFocus = options.restoreFocus !== undefined ? options.restoreFocus : document.activeElement

  const backdrop = document.createElement("div")
  backdrop.className = "dialog-backdrop"
  backdrop.dataset.dialogBackdrop = ""
  backdrop.dataset.dialogId = String(id)
  backdrop.dataset.dialogPosition = position
  backdrop.setAttribute("aria-hidden", "true")
  if (options.modal === false) backdrop.dataset.dialogNonmodal = "true"
  backdrop.style.animationTimeline = timeline

  const scroller = document.createElement("div")
  scroller.className = "dialog-scroller"
  scroller.dataset.dialogScroller = ""
  scroller.dataset.dialogId = String(id)
  scroller.dataset.dialogPosition = position
  scroller.style.setProperty("--max", resolved.maxCss)

  const tracker = document.createElement("div")
  tracker.className = "dialog-tracker"
  tracker.dataset.dialogTracker = ""

  const markers = buildSnapMarkers(position, resolved.markers)
  markers.forEach((marker) => tracker.append(marker))

  const section = document.createElement("section")
  section.className = "dialog-section card"
  if (options.id) section.id = options.id
  if (options.className) {
    options.className.split(/\s+/).filter(Boolean).forEach((cls) => section.classList.add(cls))
  }
  section.setAttribute("role", options.role || "dialog")
  section.setAttribute("aria-modal", options.modal === false ? "false" : "true")
  if (options.label) section.setAttribute("aria-label", options.label)
  if (options.labelledBy) section.setAttribute("aria-labelledby", options.labelledBy)
  section.tabIndex = -1
  section.dataset.dialogSection = ""
  section.dataset.dialogId = String(id)
  section.dataset.dialogPosition = position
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

  if (isVertical && options.showHandle !== false) {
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
  let closeFallbackTimer = null

  const getScrollPos = () => (isVertical ? scroller.scrollTop : scroller.scrollLeft)
  const getMaxScroll = () => (
    isVertical
      ? Math.max(0, scroller.scrollHeight - scroller.clientHeight)
      : Math.max(0, scroller.scrollWidth - scroller.clientWidth)
  )
  const getDismissedPos = () => (position === "left" ? getMaxScroll() : 0)
  const isDismissedPos = () => (
    position === "left"
      ? getScrollPos() >= getMaxScroll() - 2
      : getScrollPos() <= 2
  )

  const scrollToPos = (pos, instant) => {
    const behavior = (instant || prefersReducedMotion()) ? "instant" : "smooth"
    if (isVertical) {
      scroller.scrollTo({ top: pos, behavior })
    } else {
      scroller.scrollTo({ left: pos, behavior })
    }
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

    if (openFrame !== null) {
      cancelAnimationFrame(openFrame)
      openFrame = null
    }
    if (closeFallbackTimer !== null) {
      clearTimeout(closeFallbackTimer)
      closeFallbackTimer = null
    }

    delete section.dataset.open
    backdrop.remove()
    scroller.remove()

    removeEntry(targetArea, entry)
    syncArea(targetArea)

    options.onClose?.(handle)
    targetArea.dispatchEvent(new CustomEvent("dialog:close", {
      bubbles: true,
      detail: { id, handle },
    }))

    if (restoreFocus && restoreFocus instanceof HTMLElement && restoreFocus.isConnected) {
      const topEntry = globalStack[globalStack.length - 1]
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
    isOpen: () => !destroyed && !closing,
    snapTo: (target, { instant = false } = {}) => {
      if (destroyed || closing) return
      const index = resolveSnapIndex(target, resolved)
      scrollToPos(markerPos(index), instant)
    },
    close: ({ instant = false } = {}) => {
      if (destroyed) return
      if (openFrame !== null) {
        cancelAnimationFrame(openFrame)
        openFrame = null
      }

      const wasOpen = !closing
      closing = true
      delete section.dataset.open
      section.dataset.closing = "true"
      if (wasOpen) options.onDismissStart?.(handle)

      const dismissedPos = getDismissedPos()
      if (instant || prefersReducedMotion() || isDismissedPos() || scroller.clientHeight === 0) {
        scrollToPos(dismissedPos, true)
        destroy()
        return
      }

      scrollToPos(dismissedPos, false)
      closeFallbackTimer = setTimeout(() => {
        if (!destroyed) {
          scrollToPos(dismissedPos, true)
          destroy()
        }
      }, 650)
    },
  }

  const resolvedContent = typeof content === "function" ? content(handle) : content
  appendContent(body, resolvedContent)

  const entry = { id, timeline, position, area: targetArea, backdrop, scroller, section, handle }

  targetArea.append(backdrop, scroller)
  addEntry(targetArea, entry)
  syncArea(targetArea)

  tracker.addEventListener("click", (event) => {
    if (event.target === tracker) {
      handle.close()
    }
  })

  scroller.addEventListener("scroll", () => {
    if (!isDismissedPos()) armed = true
  }, { passive: true })

  scroller.addEventListener("scrollend", () => {
    if ((armed || closing) && isDismissedPos()) {
      destroy()
    }
  })

  const dismissedPos = getDismissedPos()
  if (dismissedPos > 0) {
    scrollToPos(dismissedPos, true)
  }

  const initialPos = markerPos(resolved.initialMarkerIndex)
  const instantOpen = Boolean(options.instant) || prefersReducedMotion()

  if (instantOpen) {
    scrollToPos(initialPos, true)
    armed = true
    focusDialog(section, options)
  } else {
    openFrame = requestAnimationFrame(() => {
      openFrame = null
      if (destroyed || closing) return
      scrollToPos(initialPos, false)
      focusDialog(section, options)
    })
  }

  return handle
}

function resolveArea(area) {
  if (!area) return defaultDialogArea()
  if (typeof area === "string") return document.querySelector(area)
  return area
}

function normalizePosition(position) {
  if (position === "side" || position === "right" || position === "end") return "right"
  if (position === "left" || position === "start") return "left"
  return "bottom"
}

function resolveSnaps({ position, mobile, responsive, snaps, initial, maxSize }) {
  if (position === "bottom") {
    let ratios
    let initialRatio

    if (Array.isArray(snaps) && snaps.length > 0) {
      ratios = normalizeRatios(snaps)
      initialRatio = resolveInitialRatio(initial, ratios)
    } else if (mobile && responsive) {
      ratios = [ 0.5, 0.9 ]
      initialRatio = 0.5
    } else {
      const desktopRatio = parseRatio(maxSize) || 0.85
      ratios = [ desktopRatio ]
      initialRatio = desktopRatio
    }

    const maxRatio = ratios[ratios.length - 1]
    const markers = [ "0cqh", ...ratios.map((r) => `${roundRatio(r * 100)}cqh`) ]
    const initialMarkerIndex = ratios.indexOf(initialRatio) + 1

    return {
      maxCss: `${roundRatio(maxRatio * 100)}cqh`,
      ratios,
      markers,
      initialMarkerIndex: initialMarkerIndex > 0 ? initialMarkerIndex : 1,
    }
  }

  const hasCustomSnaps = Array.isArray(snaps) && snaps.length > 0
  const ratios = hasCustomSnaps ? normalizeRatios(snaps) : [ 1 ]
  const maxRatio = ratios[ratios.length - 1]
  const maxCss = maxSize || `${roundRatio(maxRatio * 100)}cqw`
  const initialRatio = resolveInitialRatio(initial, ratios)

  if (position === "right") {
    const snapPositions = ratios.map((r) => (
      maxSize ? `calc(${maxCss} * ${roundRatio(r / maxRatio)})` : `${roundRatio(r * 100)}cqw`
    ))
    const markers = [ "0px", ...snapPositions ]
    const initialMarkerIndex = ratios.indexOf(initialRatio) + 1
    return {
      maxCss,
      ratios,
      markers,
      initialMarkerIndex: initialMarkerIndex > 0 ? initialMarkerIndex : markers.length - 1,
    }
  }

  const descending = [ ...ratios ].reverse()
  const snapPositions = descending.map((r) => {
    const hiddenFraction = 1 - (r / maxRatio)
    return hiddenFraction <= 0 ? "0px" : `calc(${maxCss} * ${roundRatio(hiddenFraction)})`
  })
  const markers = [ ...snapPositions, maxCss ]
  const initialMarkerIndex = descending.indexOf(initialRatio)

  return {
    maxCss,
    ratios: descending,
    markers,
    initialMarkerIndex: initialMarkerIndex >= 0 ? initialMarkerIndex : 0,
  }
}

function normalizeRatios(snaps) {
  const parsed = snaps
    .map((value) => parseRatio(value))
    .filter((value) => Number.isFinite(value) && value > 0)
    .map((value) => Math.min(1, value))
    .sort((a, b) => a - b)

  const unique = parsed.filter((value, index) => index === 0 || Math.abs(value - parsed[index - 1]) > 0.001)
  return unique.length > 0 ? unique : [ 0.5, 0.9 ]
}

function parseRatio(value) {
  if (typeof value === "number") {
    if (value > 1 && value <= 100) return value / 100
    return value
  }
  if (typeof value === "string") {
    const match = value.trim().match(/^(\d+(?:\.\d+)?)(?:cqh|cqw|%|dvh|vh)?$/)
    if (match) {
      const numeric = Number.parseFloat(match[1])
      return numeric > 1 ? numeric / 100 : numeric
    }
  }
  return null
}

function resolveInitialRatio(initial, ratios) {
  if (initial === null || initial === undefined) return ratios[0]
  if (Number.isInteger(initial) && initial >= 0 && initial < ratios.length && !ratios.includes(initial)) {
    return ratios[initial]
  }
  const parsed = parseRatio(initial)
  if (!Number.isFinite(parsed)) return ratios[0]
  return ratios.reduce((closest, ratio) => (
    Math.abs(ratio - parsed) < Math.abs(closest - parsed) ? ratio : closest
  ), ratios[0])
}

function resolveSnapIndex(target, resolved) {
  if (target === 0) return 0
  const parsed = parseRatio(target)
  if (Number.isFinite(parsed)) {
    const matched = resolveInitialRatio(parsed, resolved.ratios)
    const idx = resolved.ratios.indexOf(matched)
    if (idx >= 0) return idx + 1
  }
  return resolved.initialMarkerIndex
}

function buildSnapMarkers(position, positions) {
  const isVertical = position === "bottom"
  return positions.map((pos) => {
    const marker = document.createElement("div")
    marker.className = "dialog-snap"
    if (isVertical) {
      marker.style.top = pos
    } else {
      marker.style.left = pos
    }
    return marker
  })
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

function addEntry(area, entry) {
  let stack = areaStacks.get(area)
  if (!stack) {
    stack = []
    areaStacks.set(area, stack)
  }
  stack.push(entry)
  globalStack.push(entry)
}

function removeEntry(area, entry) {
  const stack = areaStacks.get(area)
  if (stack) {
    const idx = stack.indexOf(entry)
    if (idx !== -1) stack.splice(idx, 1)
  }
  const globalIdx = globalStack.indexOf(entry)
  if (globalIdx !== -1) globalStack.splice(globalIdx, 1)
}

function syncArea(area) {
  const stack = areaStacks.get(area) || []

  if (stack.length > 0) {
    area.style.timelineScope = stack.map((entry) => entry.timeline).join(", ")
    area.dataset.dialogCount = String(stack.length)
  } else {
    area.style.removeProperty("timeline-scope")
    delete area.dataset.dialogCount
  }

  stack.forEach((entry, index) => {
    const front = stack.slice(index + 1)
    const { section, scroller } = entry

    section.dataset.stackIndex = String(index)
    scroller.inert = front.length > 0

    if (front.length > 0) {
      section.style.animationName = front.map(() => "dialog-stack").join(", ")
      section.style.animationTimeline = front.map((item) => item.timeline).join(", ")
      section.style.animationRange = front.map((item) => (item.position === "left" ? "exit" : "entry")).join(", ")
      section.style.animationDirection = front.map((item) => (item.position === "left" ? "reverse" : "normal")).join(", ")
      section.style.animationFillMode = front.map(() => "both").join(", ")
      section.style.animationTimingFunction = front.map(() => "linear").join(", ")
      section.style.animationComposition = "accumulate"
      section.dataset.hasDescendants = "true"
    } else {
      section.style.removeProperty("animation-name")
      section.style.removeProperty("animation-timeline")
      section.style.removeProperty("animation-range")
      section.style.removeProperty("animation-direction")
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

function roundRatio(value) {
  return Math.round(value * 100) / 100
}
