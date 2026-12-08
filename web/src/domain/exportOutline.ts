// Port of Packages/Domain/Sources/Export/ExportOutline.swift: what an export holds before it
// is written as Markdown or HTML (boards, each board's months, each month's tasks), and the
// words and rules both formats share.
import { compareDayDate, type DayDate, type YearMonth } from './calendar'
import {
  type Board,
  type Entry,
  type EntryType,
  entryTypeTitle,
  isDeleted,
  knownEntryTypes,
  timelineOrder,
} from './model'
import { story } from './story'
import { compareNames, compareOrdinal, lines, trimmingWhitespace } from './text'

/** What an export includes besides each task's name, kind, and date. */
export interface MarkdownOptions {
  /** Problem, why, solution, impact, difficulties. */
  readonly story: boolean
  readonly metrics: boolean
  readonly linksAndTags: boolean
}

export const fullOptions: MarkdownOptions = { story: true, metrics: true, linksAndTags: true }

/** One board: no board heading. One year: dates inside it leave the year out. */
export type Scope = { kind: 'board' } | { kind: 'year'; year: number } | { kind: 'all' }

export interface Month {
  readonly month: YearMonth
  readonly entries: readonly Entry[]
}

export interface Section {
  readonly board: Board
  readonly months: readonly Month[]
}

export interface Outline {
  readonly title: string
  readonly scope: Scope
  readonly sections: readonly Section[]
  readonly options: MarkdownOptions
  readonly exportedOn: DayDate
}

export interface Group {
  readonly board: Board
  readonly entries: readonly Entry[]
}

export const sectionCount = (section: Section) =>
  section.months.reduce((sum, month) => sum + month.entries.length, 0)

export const outlineEntries = (outline: Outline) =>
  outline.sections.flatMap((section) => section.months.flatMap((month) => month.entries))

/** The year dates are written in, if the export is one year. */
export const outlineYear = (outline: Outline) =>
  outline.scope.kind === 'year' ? outline.scope.year : undefined

export function boardOutline(
  board: Board,
  entries: readonly Entry[],
  options: MarkdownOptions,
  exportedOn: DayDate,
): Outline {
  const tasks = entries.filter((e) => e.boardId === board.id && !isDeleted(e))
  return {
    title: board.name,
    scope: { kind: 'board' },
    sections: [{ board, months: months(tasks) }],
    options,
    exportedOn,
  }
}

export function yearOutline(
  year: number,
  groups: readonly Group[],
  options: MarkdownOptions,
  exportedOn: DayDate,
): Outline {
  return {
    title: String(year),
    scope: { kind: 'year', year },
    sections: groups.map((group) => ({ board: group.board, months: months(group.entries) })),
    options,
    exportedOn,
  }
}

export function allOutline(
  boards: readonly Board[],
  entries: readonly Entry[],
  options: MarkdownOptions,
  exportedOn: DayDate,
): Outline {
  const sections = boards
    .filter((board) => !isDeleted(board))
    .sort(timelineOrder)
    .map((board) => ({
      board,
      months: months(entries.filter((e) => e.boardId === board.id && !isDeleted(e))),
    }))
  return { title: 'Tenure', scope: { kind: 'all' }, sections, options, exportedOn }
}

/** Tasks by the month they start, oldest first. */
export function months(entries: readonly Entry[]): Month[] {
  const out: { month: YearMonth; entries: Entry[] }[] = []
  for (const entry of chronological(entries)) {
    const last = out[out.length - 1]
    if (last && last.month.year === entry.date.year && last.month.month === entry.date.month) {
      last.entries.push(entry)
    } else {
      out.push({ month: { year: entry.date.year, month: entry.date.month }, entries: [entry] })
    }
  }
  return out
}

export function chronological(entries: readonly Entry[]): Entry[] {
  return [...entries].sort(
    (lhs, rhs) => compareDayDate(lhs.date, rhs.date) || compareNames(lhs.name, rhs.name),
  )
}

const months3 = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec']
const monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
]

/** "12 Mar 2026". */
export const formatDay = (day: DayDate) => `${day.day} ${months3[day.month - 1]} ${day.year}`

/** "Mar 2026". */
export const formatMonth = (month: YearMonth) => `${months3[month.month - 1]} ${month.year}`

/** "March 2026", for a month heading. */
export const monthTitle = (month: YearMonth) => `${monthNames[month.month - 1]} ${month.year}`

/**
 * "6 Jan 2026", "13 - 18 Nov 2026", "25 Nov - 2 Dec 2026", "28 Dec 2025 - 3 Jan 2026". Inside
 * `year`, a span that stays in it leaves the year out: "13 - 18 Nov".
 */
export function period(entry: Entry, year: number | undefined): string {
  const start = entry.date
  const end = entry.endDate && compareDayDate(entry.endDate, start) !== 0 ? entry.endDate : start
  const suffix = start.year === year && end.year === year ? '' : ` ${end.year}`
  const short = (day: DayDate) => `${day.day} ${months3[day.month - 1]}`
  if (compareDayDate(start, end) === 0) return `${short(start)}${suffix}`
  if (start.year !== end.year) return `${formatDay(start)} - ${formatDay(end)}`
  if (start.month === end.month) return `${start.day} - ${short(end)}${suffix}`
  return `${short(start)} - ${short(end)}${suffix}`
}

export const hasStory = (entry: Entry, options: MarkdownOptions) =>
  options.story && story(entry).length > 0

/** Written out in full: it has a story or metrics the options include. Others are one line. */
export const isWrittenUp = (entry: Entry, options: MarkdownOptions) =>
  hasStory(entry, options) || (options.metrics && entry.metrics.length > 0)

/** Kinds in the order of `knownEntryTypes`, then any other kind by its raw value. */
export function kinds(entries: readonly Entry[]): { type: EntryType; count: number }[] {
  const counts = new Map<EntryType, number>()
  for (const entry of entries) counts.set(entry.type, (counts.get(entry.type) ?? 0) + 1)
  const known = knownEntryTypes.filter((type) => counts.has(type))
  const others = [...counts.keys()]
    .filter((type) => !knownEntryTypes.includes(type))
    .sort(compareOrdinal)
  return [...known, ...others].map((type) => ({ type, count: counts.get(type) ?? 0 }))
}

/** "58 Dev · 2 Bug fix · 8 with a story"; undefined when there are no tasks. */
export function kindLine(entries: readonly Entry[], options: MarkdownOptions): string | undefined {
  if (entries.length === 0) return undefined
  const parts = kinds(entries).map(({ type, count }) => `${count} ${entryTypeTitle(type)}`)
  const stories = entries.filter((entry) => hasStory(entry, options)).length
  if (stories > 0) parts.push(`${stories} with a story`)
  return parts.join(' · ')
}

/** A task's link: the text, the address it may open, and its ticket key. */
export interface TaskLink {
  readonly text: string
  /** Set only for a plain http or https address. */
  readonly href?: string
  /** "ZPLA-6280" when the address ends in one. */
  readonly key?: string
}

export function taskLink(entry: Entry): TaskLink | undefined {
  const text = trimmingWhitespace(entry.link ?? '')
  if (text === '') return undefined
  const address = text.includes('://') ? href(text) : undefined
  const key = address === undefined ? undefined : ticketKey(address)
  return {
    text,
    ...(address === undefined ? {} : { href: address }),
    ...(key === undefined ? {} : { key }),
  }
}

/**
 * `text` when it is an http or https address with a host, no user name, and nothing that could
 * end an attribute or a Markdown link: whitespace, control characters, quotes, `<>`. The text
 * itself, never a normalized form, so the Mac writes the same file.
 */
export function href(text: string): string | undefined {
  const lower = text.toLowerCase()
  const scheme = ['http://', 'https://'].find((prefix) => lower.startsWith(prefix))
  if (scheme === undefined) return undefined
  // eslint-disable-next-line no-control-regex -- control characters are what it refuses
  if (/[\s\u0000-\u001f\u007f"'<>`]/.test(text)) return undefined
  const authority = upTo(text.slice(scheme.length), /[/?#]/)
  if (authority === '' || authority.includes('@')) return undefined
  return text
}

/** The last path segment when it reads like a ticket ("T-1", "ZPLA-6280"). */
export function ticketKey(address: string): string | undefined {
  const start = address.indexOf('://')
  if (start === -1) return undefined
  const segments = upTo(address.slice(start + 3), /[?#]/)
    .split('/')
    .filter((segment) => segment !== '')
    .slice(1)
  const last = segments[segments.length - 1]
  return last !== undefined && /^[A-Z][A-Z0-9_]*-[0-9]+$/.test(last) ? last : undefined
}

/** `text` up to the first match of `stop`, or all of it. */
function upTo(text: string, stop: RegExp): string {
  const end = text.search(stop)
  return end === -1 ? text : text.slice(0, end)
}

/** One line of text: newlines would break a heading or a list. */
export const inline = (text: string) => trimmingWhitespace(lines(text).join(' '))
