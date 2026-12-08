// Port of Packages/Domain/Sources/Export/HTMLExport.swift. One self-contained HTML page for a
// board, a year, or every board: the same outline as the Markdown export, with a contents list
// by month, a summary, and a filter. Styles and script are inline and the page loads nothing.
// Every piece of user text is escaped; links open only when they are plain http or https.
import { type DayDate, formatYearMonth, type YearMonth } from './calendar'
import {
  allOutline,
  boardOutline,
  formatDay,
  formatMonth,
  fullOptions,
  hasStory,
  href,
  inline,
  isWrittenUp,
  kinds,
  type MarkdownOptions,
  monthTitle,
  type Outline,
  outlineEntries,
  outlineYear,
  period,
  sectionCount,
  type TaskLink,
  taskLink,
  yearOutline,
} from './exportOutline'
import { type InlineNode, parseInline } from './inlineMarkdown'
import { yearGroups } from './markdownExport'
import {
  type Board,
  type Entry,
  type EntryType,
  EntryTypes,
  entryTypeTitle,
  type Uuid,
} from './model'
import { policy, script, style } from './htmlTemplate'
import {
  boardPeriod,
  counted,
  displayName,
  metricChangeText,
  story,
  storyPartTitles,
  withUnit,
} from './story'
import { trimmingWhitespaceAndNewlines } from './text'

export function htmlBoard(
  board: Board,
  entries: readonly Entry[],
  exportedOn: DayDate,
  options = fullOptions,
): string {
  return write(boardOutline(board, entries, options, exportedOn))
}

export function htmlYear(
  year: number,
  boards: readonly Board[],
  entries: readonly Entry[],
  exportedOn: DayDate,
  options = fullOptions,
  boardId?: Uuid,
): string {
  return write(yearOutline(year, yearGroups(year, boards, entries, boardId), options, exportedOn))
}

export function htmlAll(
  boards: readonly Board[],
  entries: readonly Entry[],
  exportedOn: DayDate,
  options = fullOptions,
): string {
  return write(allOutline(boards, entries, options, exportedOn))
}

/** Story text as HTML: inline Markdown kept, everything else escaped. */
export const inlineHTML = (text: string) => html(parseInline(text))

function write(outline: Outline): string {
  const { options } = outline
  const entries = outlineEntries(outline)
  const year = outlineYear(outline)
  const isBoard = outline.scope.kind === 'board'
  const out = [
    '<!DOCTYPE html>',
    '<html lang="en">',
    '<head>',
    '<meta charset="utf-8">',
    '<meta name="viewport" content="width=device-width, initial-scale=1">',
    `<meta http-equiv="Content-Security-Policy" content="${policy}">`,
    '<meta name="generator" content="Tenure">',
    `<title>${escape(inline(outline.title))}</title>`,
    '<style>',
    style,
    '</style>',
    '</head>',
    '<body>',
    '<div class="page">',
    ...contents(outline),
    '<main>',
    ...header(outline),
  ]
  outline.sections.forEach((section, index) => {
    out.push('<section class="board">')
    if (!isBoard) {
      const inYear = year === undefined ? '' : ` in ${year}`
      const span = `${boardPeriod(section.board, formatMonth)} · ${counted(sectionCount(section), 'task')}${inYear}`
      out.push(
        `<div class="board-head"><h2>${escape(inline(section.board.name))}</h2>` +
          `<span>${escape(span)}</span></div>`,
      )
    }
    for (const month of section.months) {
      out.push('<div class="month-group">')
      out.push(
        `<h3 class="month" id="${anchor(index, month.month)}">${monthTitle(month.month)}` +
          ` <span>${counted(month.entries.length, 'task')}</span></h3>`,
      )
      let rows: string[] = []
      for (const entry of month.entries) {
        if (!isWrittenUp(entry, options)) {
          rows.push(row(entry, year, options))
          continue
        }
        if (rows.length > 0) {
          out.push('<ul class="rows">', ...rows, '</ul>')
          rows = []
        }
        out.push(...card(entry, year, options))
      }
      if (rows.length > 0) out.push('<ul class="rows">', ...rows, '</ul>')
      out.push('</div>')
    }
    out.push('</section>')
  })
  if (entries.length === 0) out.push('<p class="empty">No tasks.</p>')
  out.push(
    '<p class="foot">Made with Tenure</p>',
    '</main>',
    '</div>',
    '<script>',
    script,
    '</script>',
    '</body>',
    '</html>',
  )
  return out.join('\n') + '\n'
}

/** The side list: each board's months with their task counts. */
function contents(outline: Outline): string[] {
  const out = ['<nav class="contents">', '<h2>Contents</h2>']
  outline.sections.forEach((section, index) => {
    if (section.months.length === 0) return
    if (outline.scope.kind !== 'board') out.push(`<p>${escape(inline(section.board.name))}</p>`)
    for (const month of section.months) {
      out.push(
        `<a href="#${anchor(index, month.month)}">${monthTitle(month.month)}` +
          ` <small>${month.entries.length}</small></a>`,
      )
    }
  })
  out.push('</nav>')
  return out
}

/** Title, when it was exported, counts, and the filter. */
function header(outline: Outline): string[] {
  const { options } = outline
  const entries = outlineEntries(outline)
  let sub = `Exported from Tenure on ${formatDay(outline.exportedOn)}`
  const first = outline.sections[0]
  if (outline.scope.kind === 'board' && first) {
    sub = `${boardPeriod(first.board, formatMonth)} · ${sub}`
  }
  const out = [
    '<header class="top">',
    `<h1>${escape(inline(outline.title))}</h1>`,
    `<p class="sub">${escape(sub)}</p>`,
  ]
  const stats = [stat(entries.length, 'task')]
  if (outline.scope.kind !== 'board') stats.push(stat(outline.sections.length, 'board'))
  const stories = entries.filter((entry) => hasStory(entry, options)).length
  if (stories > 0) {
    stats.push(`<div class="stat"><b>${stories}</b><span>with a story</span></div>`)
  }
  const measured = options.metrics ? entries.filter((entry) => entry.metrics.length > 0).length : 0
  if (measured > 0) {
    stats.push(`<div class="stat"><b>${measured}</b><span>with metrics</span></div>`)
  }
  out.push('<div class="stats">' + stats.join('') + '</div>')
  if (entries.length > 0) {
    const chips = ['<button type="button" class="chip on" data-filter="all">All</button>']
    for (const { type, count } of kinds(entries)) {
      chips.push(
        `<button type="button" class="chip" data-filter="kind:${escape(type)}">` +
          `${escape(entryTypeTitle(type))} ${count}</button>`,
      )
    }
    if (stories > 0) {
      chips.push('<button type="button" class="chip" data-filter="story">With a story</button>')
    }
    out.push(
      '<div class="tools"><input type="search" class="search"' +
        ' placeholder="Filter by name, ticket, or tag" aria-label="Filter tasks">' +
        chips.join('') +
        '</div>',
    )
  }
  out.push('</header>')
  return out
}

const stat = (count: number, noun: string) =>
  `<div class="stat"><b>${count}</b><span>${count === 1 ? noun : noun + 's'}</span></div>`

/** A task with nothing written up: one row. */
function row(entry: Entry, year: number | undefined, options: MarkdownOptions): string {
  const cells = [
    `<span class="date">${escape(period(entry, year))}</span>`,
    `<span class="name">${escape(inline(displayName(entry)))}${tags(entry, options)}</span>`,
    pill(entry.type),
  ]
  const link = options.linksAndTags ? taskLink(entry) : undefined
  if (link) cells.push(linkHTML(link))
  return `<li class="task row"${attributes(entry, options)}>` + cells.join('') + '</li>'
}

/** A written-up task: heading, facts, the story beside its labels, the metrics. */
function card(entry: Entry, year: number | undefined, options: MarkdownOptions): string[] {
  const facts = [pill(entry.type), `<span>${escape(period(entry, year))}</span>`]
  const link = options.linksAndTags ? taskLink(entry) : undefined
  if (link) facts.push(linkHTML(link))
  const out = [
    `<article class="task card ${kindClass(entry.type)}"${attributes(entry, options)}>`,
    `<h4>${escape(inline(displayName(entry)))}</h4>`,
    '<p class="facts">' + facts.join('') + tags(entry, options) + '</p>',
  ]
  const parts = story(entry)
  if (options.story && parts.length > 0) {
    out.push('<dl class="story">')
    for (const { part, text } of parts) {
      const impact = part === 'impact' ? ' class="impact"' : ''
      out.push(`<dt${impact}>${storyPartTitles[part]}</dt>`)
      out.push(`<dd${impact}>${inlineHTML(trimmingWhitespaceAndNewlines(text))}</dd>`)
    }
    out.push('</dl>')
  }
  if (options.metrics && entry.metrics.length > 0) {
    out.push('<div class="metrics">')
    for (const metric of entry.metrics) {
      let values = ''
      if (metric.before !== undefined) {
        values += `<s>${escape(inline(withUnit(metric, metric.before)))}</s> &rarr; `
      }
      values += `<b>${escape(inline(withUnit(metric, metric.after)))}</b>`
      const change = metricChangeText(metric)
      if (change !== undefined) values += ` <em>${escape(change)}</em>`
      const cells = [
        `<span class="label">${escape(inline(metric.label))}</span>`,
        `<span class="values">${values}</span>`,
      ]
      const note = inline(metric.note ?? '')
      if (note !== '') cells.push(`<span class="note">${escape(note)}</span>`)
      out.push('<div class="metric">' + cells.join('') + '</div>')
    }
    out.push('</div>')
  }
  out.push('</article>')
  return out
}

/** The kind and the words the filter searches. */
function attributes(entry: Entry, options: MarkdownOptions): string {
  const words = [inline(displayName(entry))]
  if (options.linksAndTags) {
    const link = taskLink(entry)
    if (link) words.push(link.text)
    words.push(...entry.tags.map(inline))
  }
  const storyFlag = hasStory(entry, options) ? ' data-story' : ''
  return ` data-kind="${escape(entry.type)}"${storyFlag} data-text="${escape(words.join(' '))}"`
}

const pill = (type: EntryType) =>
  `<span class="pill ${kindClass(type)}">${escape(entryTypeTitle(type))}</span>`

function kindClass(type: EntryType): string {
  switch (type) {
    case EntryTypes.product:
      return 'k-product'
    case EntryTypes.dev:
      return 'k-dev'
    case EntryTypes.bugFix:
      return 'k-bug'
    case EntryTypes.findings:
      return 'k-find'
    default:
      return 'k-other'
  }
}

function linkHTML(link: TaskLink): string {
  if (link.href === undefined) return `<span class="link">${escape(inline(link.text))}</span>`
  return `<a class="link" href="${escape(link.href)}">${escape(link.key ?? link.href)}</a>`
}

function tags(entry: Entry, options: MarkdownOptions): string {
  if (!options.linksAndTags) return ''
  return entry.tags
    .map(inline)
    .filter((tag) => tag !== '')
    .map((tag) => `<span class="tag">${escape(tag)}</span>`)
    .join('')
}

const anchor = (section: number, month: YearMonth) => `m${section}-${formatYearMonth(month)}`

function html(nodes: readonly InlineNode[]): string {
  return nodes
    .map((node) => {
      switch (node.kind) {
        case 'text':
          return escape(node.text)
        case 'code':
          return `<code>${escape(node.text)}</code>`
        case 'strong':
          return `<strong>${html(node.children)}</strong>`
        case 'emphasis':
          return `<em>${html(node.children)}</em>`
        case 'link': {
          const target = href(node.target)
          return target === undefined
            ? html(node.children)
            : `<a href="${escape(target)}">${html(node.children)}</a>`
        }
      }
    })
    .join('')
}

const escapes: Record<string, string> = {
  '&': '&amp;',
  '<': '&lt;',
  '>': '&gt;',
  '"': '&quot;',
  "'": '&#39;',
}

export const escape = (text: string) => text.replace(/[&<>"']/g, (char) => escapes[char] ?? char)
