// Story text as shown: the domain's inline Markdown, with each link's target checked. Links
// keep only http and https, as `StoryText` on the Mac. The result is a tree of plain values
// that React renders as text: nothing here ever becomes HTML.
import {
  type InlineNode as DomainNode,
  parseInline as parseDomain,
} from '../../domain/inlineMarkdown'
import { safeUrl } from '../format'

export type InlineNode =
  | { kind: 'text'; text: string }
  | { kind: 'strong' | 'emphasis'; children: InlineNode[] }
  | { kind: 'code'; text: string }
  /** `href` is undefined for a link that is not http or https: it shows as its text only. */
  | { kind: 'link'; href: string | undefined; children: InlineNode[] }

export function parseInline(source: string): InlineNode[] {
  return parseDomain(source).map(checked)
}

function checked(node: DomainNode): InlineNode {
  switch (node.kind) {
    case 'text':
    case 'code':
      return node
    case 'strong':
    case 'emphasis':
      return { kind: node.kind, children: node.children.map(checked) }
    case 'link':
      return { kind: 'link', href: safeUrl(node.target), children: node.children.map(checked) }
  }
}

/** The text alone, for a card's one-line excerpt. */
export function plainText(nodes: readonly InlineNode[]): string {
  return nodes
    .map((node) =>
      node.kind === 'text' || node.kind === 'code' ? node.text : plainText(node.children),
    )
    .join('')
}
