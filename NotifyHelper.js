// UI and interaction helpers for Omarchy Notify

function formatRelativeTime(timestamp) {
  if (!timestamp || timestamp <= 0) return ""
  var now = Date.now()
  var diffSec = Math.floor((now - timestamp) / 1000)

  if (diffSec < 15) return "Just now"
  if (diffSec < 60) return diffSec + "s ago"

  var diffMin = Math.floor(diffSec / 60)
  if (diffMin < 60) return diffMin + "m ago"

  var diffHours = Math.floor(diffMin / 60)
  if (diffHours < 24) return diffHours + "h ago"

  var d = new Date(timestamp)
  var hours = String(d.getHours()).padStart(2, "0")
  var mins = String(d.getMinutes()).padStart(2, "0")
  return hours + ":" + mins
}

function urgencyName(urgency) {
  switch (urgency) {
    case 2: return "Critical"
    case 0: return "Low"
    default: return "Normal"
  }
}

function resolveIcon(icon) {
  var value = String(icon || "").trim()
  if (value.length === 0) return ""
  if (value.indexOf("file://") === 0 || value.indexOf("image://") === 0) return value
  if (value.charAt(0) === "/") return "file://" + encodeURI(value)
  return ""
}

function cleanAppName(app) {
  var name = String(app || "").trim()
  if (!name || name === "notify-send") return "System"
  if (name === "omarchy-action") return "Omarchy"
  return name.charAt(0).toUpperCase() + name.slice(1)
}

if (typeof module !== "undefined") {
  module.exports = {
    formatRelativeTime: formatRelativeTime,
    urgencyName: urgencyName,
    resolveIcon: resolveIcon,
    cleanAppName: cleanAppName
  }
}
