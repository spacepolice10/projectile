const WEEKDAYS = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]
const WEEKDAY_CODES = ["sun", "mon", "tue", "wed", "thu", "fri", "sat"]
const WEEKDAY_LABELS = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
const MONTH_ABBRS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

function ordinal(n) {
  const mod100 = n % 100
  if (mod100 >= 11 && mod100 <= 13) return `${n}th`
  switch (n % 10) {
    case 1: return `${n}st`
    case 2: return `${n}nd`
    case 3: return `${n}rd`
    default: return `${n}th`
  }
}

function pad2(n) {
  return String(n).padStart(2, "0")
}

function findWeekday(token) {
  if (!token || token.length < 3) return -1
  return WEEKDAYS.findIndex((name) => name.startsWith(token))
}

export function repeatPresets(anchorISO) {
  const anchor = new Date(`${anchorISO}T00:00:00Z`)
  if (Number.isNaN(anchor.getTime())) return []

  const wday = anchor.getUTCDay()
  const day = anchor.getUTCDate()
  const month = anchor.getUTCMonth() + 1

  return [
    { name: "Daily", value: "daily", meta: "Every day", label: "Daily" },
    { name: "Weekdays", value: "weekdays", meta: "Mon–Fri", label: "Weekdays" },
    { name: "Weekly", value: `weekly:${WEEKDAY_CODES[wday]}`, meta: `Every ${WEEKDAY_LABELS[wday]}`, label: `Weekly on ${WEEKDAY_LABELS[wday]}` },
    { name: "Monthly", value: `monthly:${day}`, meta: `On the ${ordinal(day)}`, label: `Monthly on the ${ordinal(day)}` },
    { name: "Yearly", value: `yearly:${pad2(month)}-${pad2(day)}`, meta: `${MONTH_ABBRS[month - 1]} ${day}`, label: `Yearly on ${MONTH_ABBRS[month - 1]} ${day}` },
  ]
}

export function repeatSuggestions(input, anchorISO) {
  const query = input.trim().toLowerCase().replace(/\b([a-z]{3,})\.(?=\s|$)/g, "$1")
  if (!query) return []

  const anchor = new Date(`${anchorISO}T00:00:00Z`)
  if (Number.isNaN(anchor.getTime())) return []

  const anchorWday = anchor.getUTCDay()
  const anchorDay = anchor.getUTCDate()
  const anchorMonth = anchor.getUTCMonth() + 1
  const results = []
  const push = (value, label) => {
    if (!results.some((r) => r.value === value)) results.push({ value, label })
  }

  let match
  if (/^(daily|everyday|every\s+day|day)$/.test(query)) {
    push("daily", "Daily")
  } else if (/^(weekdays?|workdays?|mon\s*[-–]\s*fri)$/.test(query)) {
    push("weekdays", "Weekdays")
  } else if ((match = query.match(/^(?:every\s+)?(\d+)\s*(?:d|days?)$/))) {
    const n = Number(match[1])
    if (n === 1) push("daily", "Daily")
    else if (n >= 2 && n <= 365) push(`every:${n}:days`, `Every ${n} days`)
  } else if (/^(biweekly|fortnightly)$/.test(query)) {
    push(`every:2:weeks:${WEEKDAY_CODES[anchorWday]}`, `Every 2 weeks on ${WEEKDAY_LABELS[anchorWday]}`)
  } else if (/^(weekly|every\s+week|week)$/.test(query)) {
    push(`weekly:${WEEKDAY_CODES[anchorWday]}`, `Weekly on ${WEEKDAY_LABELS[anchorWday]}`)
    push(`every:2:weeks:${WEEKDAY_CODES[anchorWday]}`, `Every 2 weeks on ${WEEKDAY_LABELS[anchorWday]}`)
  } else if ((match = query.match(/^(?:every\s+)?(\d+)\s*(?:w|weeks?)(?:\s+(?:on\s+)?([a-z]+))?$/))) {
    const n = Number(match[1])
    const wday = match[2] ? findWeekday(match[2]) : anchorWday
    if (n >= 1 && n <= 52 && wday >= 0) {
      const value = n === 1 ? `weekly:${WEEKDAY_CODES[wday]}` : `every:${n}:weeks:${WEEKDAY_CODES[wday]}`
      const label = n === 1 ? `Weekly on ${WEEKDAY_LABELS[wday]}` : `Every ${n} weeks on ${WEEKDAY_LABELS[wday]}`
      push(value, label)
    }
  } else if (/^(last(\s+day)?|end\s+of\s+month|monthly\s+last)$/.test(query)) {
    push("monthly:last", "Monthly on the last day")
  } else if (/^(quarterly|every\s+quarter)$/.test(query)) {
    push(`every:3:months:${anchorDay}`, `Every 3 months on the ${ordinal(anchorDay)}`)
  } else if (/^(monthly|every\s+month|month)$/.test(query)) {
    push(`monthly:${anchorDay}`, `Monthly on the ${ordinal(anchorDay)}`)
    push("monthly:last", "Monthly on the last day")
  } else if ((match = query.match(/^(?:every\s+)?(\d+)\s*(?:mo|months?)$/))) {
    const n = Number(match[1])
    if (n >= 1 && n <= 24) {
      const value = n === 1 ? `monthly:${anchorDay}` : `every:${n}:months:${anchorDay}`
      const label = n === 1 ? `Monthly on the ${ordinal(anchorDay)}` : `Every ${n} months on the ${ordinal(anchorDay)}`
      push(value, label)
    }
  } else if ((match = query.match(/^(?:monthly\s+(?:on\s+)?(?:the\s+)?)?(\d{1,2})(?:st|nd|rd|th)?$/))) {
    const d = Number(match[1])
    if (d >= 1 && d <= 31) {
      push(`monthly:${d}`, `Monthly on the ${ordinal(d)}`)
    }
  } else if (/^(yearly|annually|every\s+year|year)$/.test(query)) {
    push(`yearly:${pad2(anchorMonth)}-${pad2(anchorDay)}`, `Yearly on ${MONTH_ABBRS[anchorMonth - 1]} ${anchorDay}`)
  } else if ((match = query.match(/^(?:every\s+|weekly\s+(?:on\s+)?)?([a-z]+)$/))) {
    const wday = findWeekday(match[1])
    if (wday >= 0) {
      push(`weekly:${WEEKDAY_CODES[wday]}`, `Weekly on ${WEEKDAY_LABELS[wday]}`)
      push(`every:2:weeks:${WEEKDAY_CODES[wday]}`, `Every 2 weeks on ${WEEKDAY_LABELS[wday]}`)
    }
  }

  return results
}
