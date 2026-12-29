export interface ParsedQuickTask {
  title: string
  dueDate: Date | null
  datePreview: string | null
}

const RELATIVE_DATE_REGEX = /(今天|明天|后天|下周)(?:\s*(\d{1,2})[:：](\d{2}))?/
const MONTH_DAY_REGEX = /(\d{1,2})月(\d{1,2})[日号](?:\s*(\d{1,2})[:：](\d{2}))?/

/**
 * 解析中文轻量日期/时间短语：
 * - "明天 18:00 软著申请" -> title: "软著申请", dueDate: 明天 18:00
 * - "今天 9:30 开会" -> title: "开会", dueDate: 今天 09:30
 * - "12月21日 09:00 发版" -> title: "发版", dueDate: 12月21日 09:00
 * - "后天 整理周报" -> title: "整理周报", dueDate: 后天 18:00
 */
export function parseQuickTask(raw: string, now: Date = new Date()): ParsedQuickTask {
  const trimmed = raw.trim()
  if (!trimmed) {
    return { title: '', dueDate: null, datePreview: null }
  }

  let dueDate: Date | null = null
  let preview: string | null = null
  let cleaned = trimmed

  const relMatch = RELATIVE_DATE_REGEX.exec(trimmed)
  if (relMatch) {
    const keyword = relMatch[1]
    const hourStr = relMatch[2]
    const minStr = relMatch[3]

    let dayOffset = 0
    if (keyword === '明天') dayOffset = 1
    else if (keyword === '后天') dayOffset = 2
    else if (keyword === '下周') dayOffset = 7

    const baseDay = new Date(now.getFullYear(), now.getMonth(), now.getDate() + dayOffset)
    let hour = 18
    let minute = 0
    let hasExplicitTime = false

    if (hourStr !== undefined && minStr !== undefined) {
      const parsedHour = Number.parseInt(hourStr, 10)
      const parsedMin = Number.parseInt(minStr, 10)
      if (
        !Number.isNaN(parsedHour) &&
        !Number.isNaN(parsedMin) &&
        parsedHour >= 0 &&
        parsedHour <= 23 &&
        parsedMin >= 0 &&
        parsedMin <= 59
      ) {
        hour = parsedHour
        minute = parsedMin
        hasExplicitTime = true
      }
    } else if (dayOffset === 0 && now.getHours() >= 18) {
      hour = Math.min(now.getHours() + 1, 23)
      minute = 0
    }

    dueDate = new Date(baseDay.getFullYear(), baseDay.getMonth(), baseDay.getDate(), hour, minute, 0, 0)
    const hh = String(hour).padStart(2, '0')
    const mm = String(minute).padStart(2, '0')
    preview = hasExplicitTime ? `${keyword} ${hh}:${mm}` : keyword
    cleaned = `${trimmed.slice(0, relMatch.index)} ${trimmed.slice(relMatch.index + relMatch[0].length)}`.trim()
  } else {
    const mdMatch = MONTH_DAY_REGEX.exec(trimmed)
    if (mdMatch) {
      const month = Number.parseInt(mdMatch[1], 10)
      const day = Number.parseInt(mdMatch[2], 10)
      const hourStr = mdMatch[3]
      const minStr = mdMatch[4]

      if (month >= 1 && month <= 12 && day >= 1 && day <= 31) {
        let year = now.getFullYear()
        const candidate = new Date(year, month - 1, day)
        if (candidate.getMonth() === month - 1 && candidate.getDate() === day) {
          const today = new Date(now.getFullYear(), now.getMonth(), now.getDate())
          if (candidate.getTime() < today.getTime()) {
            year += 1
          }
          let hour = 18
          let minute = 0
          let hasExplicitTime = false

          if (hourStr !== undefined && minStr !== undefined) {
            const parsedHour = Number.parseInt(hourStr, 10)
            const parsedMin = Number.parseInt(minStr, 10)
            if (
              !Number.isNaN(parsedHour) &&
              !Number.isNaN(parsedMin) &&
              parsedHour >= 0 &&
              parsedHour <= 23 &&
              parsedMin >= 0 &&
              parsedMin <= 59
            ) {
              hour = parsedHour
              minute = parsedMin
              hasExplicitTime = true
            }
          }

          dueDate = new Date(year, month - 1, day, hour, minute, 0, 0)
          const hh = String(hour).padStart(2, '0')
          const mm = String(minute).padStart(2, '0')
          preview = hasExplicitTime ? `${month}月${day}日 ${hh}:${mm}` : `${month}月${day}日`
          cleaned = `${trimmed.slice(0, mdMatch.index)} ${trimmed.slice(mdMatch.index + mdMatch[0].length)}`.trim()
        }
      }
    }
  }

  cleaned = cleaned.replace(/\s{2,}/g, ' ').trim()
  if (!cleaned) {
    cleaned = trimmed
  }

  return { title: cleaned, dueDate, datePreview: preview }
}

export function isTaskOverdue(dueDateIso: string | null, isCompleted: boolean, now: Date = new Date()): boolean {
  if (!dueDateIso || isCompleted) return false
  const due = new Date(dueDateIso)
  return !Number.isNaN(due.getTime()) && due.getTime() < now.getTime()
}

export function formatDueDate(dueDateIso: string | null, now: Date = new Date()): string {
  if (!dueDateIso) return ''
  const due = new Date(dueDateIso)
  if (Number.isNaN(due.getTime())) return ''

  const todayStart = new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime()
  const dueStart = new Date(due.getFullYear(), due.getMonth(), due.getDate()).getTime()
  const diffDays = Math.round((dueStart - todayStart) / 86_400_000)

  const hh = String(due.getHours()).padStart(2, '0')
  const mm = String(due.getMinutes()).padStart(2, '0')
  const timePart = `${hh}:${mm}`

  if (diffDays === 0) return `今天 ${timePart}`
  if (diffDays === 1) return `明天 ${timePart}`
  if (diffDays === 2) return `后天 ${timePart}`
  if (diffDays === -1) return `昨天 ${timePart}`

  const month = due.getMonth() + 1
  const day = due.getDate()
  if (due.getFullYear() === now.getFullYear()) {
    return `${month}月${day}日 ${timePart}`
  }
  return `${due.getFullYear()}/${month}/${day} ${timePart}`
}

export function toDatetimeLocalValue(iso: string | null): string {
  if (!iso) return ''
  const d = new Date(iso)
  if (Number.isNaN(d.getTime())) return ''
  const pad = (n: number) => String(n).padStart(2, '0')
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}T${pad(d.getHours())}:${pad(d.getMinutes())}`
}

export function formatFileSize(bytes: number): string {
  if (bytes < 1024) return `${bytes} B`
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`
  return `${(bytes / (1024 * 1024)).toFixed(1)} MB`
}
