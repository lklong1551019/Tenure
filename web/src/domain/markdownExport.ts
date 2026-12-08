// Port of Packages/Domain/Sources/Export/MarkdownExport.swift. Plain Markdown for a CV or a
// review: one board, one year, everything, or one task. Boards come newest first; within a
// board, tasks are grouped by the month they start, oldest first. A task with a story or
// metrics is written out under its own heading and ends with a rule; any other task is one
// list line. Dates use English month names, so the file is the same everywhere.
import type { DayDate } from './calendar'
import {
  allOutline,
  boardOutline,
  chronological,
  formatDay,
  formatMonth,
  fullOptions,
  type Group,
  inline,
  isWrittenUp,
  kindLine,
  type MarkdownOptions,
  monthTitle,
  type Outline,
  outlineEntries,
  outlineYear,
  period,
  sectionCount,
  taskLink,
  yearOutline,
} from './exportOutline'
import {
  type Board,
  type Entry,
  entryTypeTitle,
  isDeleted,
  type Metric,
  timelineOrder,
  type Uuid,
} from './model'
import {
  boardPeriod,
  counted,
  displayName,
  entryYears,
  metricChangeText,
  story,
  storyPartTitles,
  touches,
  withUnit,
} from './story'
import { trimmingWhitespace, trimmingWhitespaceAndNewlines } from './text'

/** `# Board`, then each month as `##`, its written-up tasks as `###`. */
export function exportBoard(
  board: Board,
  entries: readonly Entry[],
  exportedOn: DayDate,
  options = fullOptions,
): string {
  return write(boardOutline(board, entries, options, exportedOn))
}

/** `# Year`, then each board with tasks in that year as `##`, its months as `###`. */
export function exportYear(
  year: number,
  boards: readonly Board[],
  entries: readonly Entry[],
  exportedOn: DayDate,
  options = fullOptions,
  boardId?: Uuid,
): string {
  return write(yearOutline(year, yearGroups(year, boards, entries, boardId), options, exportedOn))
}

/** Every board, newest first, as `##` under `# Tenure`, its months as `###`. */
export function exportAll(
  boards: readonly Board[],
  entries: readonly Entry[],
  exportedOn: DayDate,
  options = fullOptions,
): string {
  return write(allOutline(boards, entries, options, exportedOn))
}

/** One task as `#`, its story parts as `##`, for the clipboard. */
export function exportEntry(entry: Entry, options = fullOptions): string {
  return entryBlocks(entry, 1, undefined, options).join('\n\n') + '\n'
}

/** Tasks that `exportYear` would include, per board; boards with none are left out. */
export function yearGroups(
  year: number,
  boards: readonly Board[],
  entries: readonly Entry[],
  boardId?: Uuid,
): Group[] {
  return boards
    .filter((board) => !isDeleted(board) && (boardId === undefined || board.id === boardId))
    .sort(timelineOrder)
    .flatMap((board) => {
      const tasks = entries.filter(
        (e) => e.boardId === board.id && !isDeleted(e) && touches(e, year),
      )
      return tasks.length === 0 ? [] : [{ board, entries: chronological(tasks) }]
    })
}

/** Years with at least one task, newest first. */
export function exportYears(entries: readonly Entry[]): number[] {
  const years = new Set(entries.filter((e) => !isDeleted(e)).flatMap(entryYears))
  return [...years].sort((lhs, rhs) => rhs - lhs)
}

/** `CharacterSet.controlCharacters` (Cc and Cf), newlines, and characters file systems refuse. */
// eslint-disable-next-line no-control-regex -- matching control characters is the point
const unsafeFileCharacter = /[/\\:?*"<>|\p{Cc}\p{Cf}\n\r\u000B\u000C\u0085\u2028\u2029]/gu

/** "Zalo", "Tenure 2026": a file name, without the extension, safe on any file system. */
export function fileName(title: string): string {
  const cleaned = trimmingWhitespace(title.replace(unsafeFileCharacter, '-'))
  return cleaned === '' ? 'Tenure' : cleaned
}

/** Blocks of Markdown, joined by blank lines; list lines in a row stay one list. */
function write(outline: Outline): string {
  const { options } = outline
  const entries = outlineEntries(outline)
  const year = outlineYear(outline)
  const isBoard = outline.scope.kind === 'board'
  const blocks = [`# ${inline(outline.title)}`]
  const exported = `Exported from Tenure on ${formatDay(outline.exportedOn)}`
  const first = outline.sections[0]
  if (isBoard && first) {
    blocks.push(
      `${boardPeriod(first.board, formatMonth)} · ${counted(sectionCount(first), 'task')}`,
    )
    blocks.push(exported)
  } else {
    blocks.push(
      `${exported} · ${counted(entries.length, 'task')} · ${counted(outline.sections.length, 'board')}`,
    )
  }
  const kindsLine = kindLine(entries, options)
  if (kindsLine !== undefined) blocks.push(kindsLine)
  const monthLevel = isBoard ? 2 : 3
  for (const section of outline.sections) {
    if (!isBoard) {
      const inYear = year === undefined ? '' : ` in ${year}`
      blocks.push(`## ${inline(section.board.name)}`)
      blocks.push(
        `${boardPeriod(section.board, formatMonth)} · ${counted(sectionCount(section), 'task')}${inYear}`,
      )
    }
    for (const month of section.months) {
      blocks.push(`${'#'.repeat(monthLevel)} ${monthTitle(month.month)}`)
      let list: string[] = []
      for (const entry of month.entries) {
        if (!isWrittenUp(entry, options)) {
          list.push(listLine(entry, year, options))
          continue
        }
        if (list.length > 0) {
          blocks.push(list.join('\n'))
          list = []
        }
        blocks.push(...entryBlocks(entry, monthLevel + 1, year, options), '---')
      }
      if (list.length > 0) blocks.push(list.join('\n'))
    }
  }
  return blocks.join('\n\n') + '\n'
}

/** `- **Name** · Dev · 6 Jan · [ZPLA-4926](https://...)` */
function listLine(entry: Entry, year: number | undefined, options: MarkdownOptions): string {
  const facts = [
    `**${inline(displayName(entry))}**`,
    entryTypeTitle(entry.type),
    ...details(entry, year, options),
  ]
  return '- ' + facts.join(' · ')
}

/** The date, then the link and tags when the options include them. */
function details(entry: Entry, year: number | undefined, options: MarkdownOptions): string[] {
  const facts = [period(entry, year)]
  if (!options.linksAndTags) return facts
  const link = taskLink(entry)
  if (link) {
    if (link.href !== undefined && link.key !== undefined && !/[()]/.test(link.href)) {
      facts.push(`[${link.key}](${link.href})`)
    } else if (link.text.includes('://')) {
      facts.push(`<${link.text}>`)
    } else {
      facts.push(inline(link.text))
    }
  }
  const tags = entry.tags.map((tag) => inline(tag).replaceAll('`', "'")).filter((tag) => tag !== '')
  if (tags.length > 0) facts.push(tags.map((tag) => `\`${tag}\``).join(' '))
  return facts
}

/** A written-up task: heading, a quoted line of facts, the story, the metrics. */
function entryBlocks(
  entry: Entry,
  level: number,
  year: number | undefined,
  options: MarkdownOptions,
): string[] {
  const blocks = [
    `${'#'.repeat(level)} ${inline(displayName(entry))}`,
    '> ' + [`**${entryTypeTitle(entry.type)}**`, ...details(entry, year, options)].join(' · '),
  ]
  if (options.story) {
    for (const { part, text } of story(entry)) {
      blocks.push(`${'#'.repeat(level + 1)} ${storyPartTitles[part]}`)
      blocks.push(trimmingWhitespaceAndNewlines(text))
    }
  }
  if (options.metrics && entry.metrics.length > 0) blocks.push(...metricBlocks(entry.metrics))
  return blocks
}

/** A table without the columns no metric fills, then each note in italics. */
function metricBlocks(metrics: readonly Metric[]): string[] {
  const hasBefore = metrics.some((metric) => metric.before !== undefined)
  const hasChange = metrics.some((metric) => metricChangeText(metric) !== undefined)
  const header = [
    'Metric',
    ...(hasBefore ? ['Before'] : []),
    'After',
    ...(hasChange ? ['Change'] : []),
  ]
  const rows = [row(header), '|' + '---|'.repeat(header.length)]
  for (const metric of metrics) {
    const cells = [metric.label]
    if (hasBefore) cells.push(metric.before === undefined ? '' : withUnit(metric, metric.before))
    cells.push(withUnit(metric, metric.after))
    if (hasChange) cells.push(metricChangeText(metric) ?? '')
    rows.push(row(cells.map(cell)))
  }
  const blocks = [rows.join('\n')]
  for (const metric of metrics) {
    const note = inline(metric.note ?? '')
    if (note === '') continue
    const label = inline(metric.label)
    blocks.push(label === '' ? `*${note}*` : `*${label}: ${note}*`)
  }
  return blocks
}

const row = (cells: readonly string[]) => '| ' + cells.join(' | ') + ' |'

/** A table cell: one line, pipes escaped. */
const cell = (text: string) => inline(text).replaceAll('|', '\\|')
