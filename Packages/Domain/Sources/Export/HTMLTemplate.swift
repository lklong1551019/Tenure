/// The fixed parts of `HTMLExport`'s page: its policy, styles, and filter script. The web's
/// `htmlTemplate.ts` holds the same text, character for character; the fixtures fail when
/// they differ. Colors are the tokens of `Theme.swift`, light and dark.
enum HTMLTemplate {
    /// Nothing loads from anywhere; only the inline style and script run.
    static let policy = "default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'"

    static let style = #"""
        :root {
          color-scheme: light dark;
          --ground: #f7f8fa; --sidebar: #eef1f4; --surface: #ffffff; --sunken: #f3f5f8;
          --border: #e3e7ec; --border-strong: #d3d9e0;
          --ink: #111827; --ink-2: #374151; --muted: #6b7280; --accent: #0f766e;
          --success: #15803d; --danger: #b91c1c; --danger-soft: #fee2e2;
          --warning: #92400e; --warning-soft: #fef3c7; --violet: #6d28d9; --violet-soft: #ede9fe;
          --blue: #1d4ed8; --blue-soft: #dbeafe; --teal-soft: #e3f4f1;
          --shadow: 0 1px 2px rgba(17, 24, 39, 0.07);
          --font: -apple-system, BlinkMacSystemFont, 'SF Pro Text', 'Segoe UI', Roboto, 'Helvetica Neue', Arial, sans-serif;
          --mono: ui-monospace, 'SF Mono', Menlo, Consolas, monospace;
        }
        @media (prefers-color-scheme: dark) {
          :root {
            --ground: #16181b; --sidebar: #1c1f23; --surface: #23272c; --sunken: #1a1d21;
            --border: #30353c; --border-strong: #3e444c;
            --ink: #f3f4f6; --ink-2: #d1d5db; --muted: #9ca3af; --accent: #2dd4bf;
            --success: #86efac; --danger: #fca5a5; --danger-soft: #3f1d1d;
            --warning: #fcd34d; --warning-soft: #3a2e12; --violet: #c4b5fd; --violet-soft: #2e2650;
            --blue: #93c5fd; --blue-soft: #1b2a47; --teal-soft: #123a35;
            --shadow: 0 1px 2px rgba(0, 0, 0, 0.35);
          }
        }
        * { box-sizing: border-box; }
        [hidden] { display: none !important; }
        body { margin: 0; font: 14px/1.55 var(--font); color: var(--ink); background: var(--ground); }
        a { color: var(--accent); }
        .page { display: grid; grid-template-columns: 220px minmax(0, 1fr); max-width: 1180px; margin: 0 auto; }
        .contents { position: sticky; top: 0; align-self: start; max-height: 100vh; overflow: auto; padding: 32px 14px 32px 20px; font-size: 13px; }
        .contents h2 { margin: 0 0 8px; font-size: 11px; letter-spacing: .05em; text-transform: uppercase; color: var(--muted); }
        .contents p { margin: 12px 8px 4px; font-weight: 600; }
        .contents a { display: flex; justify-content: space-between; gap: 8px; padding: 4px 8px; border-radius: 6px; color: var(--ink-2); text-decoration: none; }
        .contents a:hover { background: var(--sidebar); }
        .contents small { color: var(--muted); }
        main { padding: 32px 36px 48px; min-width: 0; }
        .top h1 { margin: 0; font-size: 30px; letter-spacing: -.01em; }
        .sub { margin: 2px 0 14px; color: var(--muted); }
        .stats { display: flex; flex-wrap: wrap; gap: 8px; margin-bottom: 14px; }
        .stat { min-width: 96px; padding: 8px 14px; border: 1px solid var(--border); border-radius: 10px; background: var(--surface); }
        .stat b { display: block; font-size: 20px; line-height: 1.2; }
        .stat span { font-size: 12px; color: var(--muted); }
        .tools { display: none; flex-wrap: wrap; gap: 8px; align-items: center; }
        .js .tools { display: flex; }
        .search { flex: 1; min-width: 200px; height: 32px; padding: 0 10px; border: 1px solid var(--border-strong); border-radius: 8px; font: inherit; color: inherit; background: var(--surface); }
        .chip { height: 28px; padding: 0 11px; border: 1px solid var(--border-strong); border-radius: 999px; font: 12px var(--font); color: var(--ink-2); background: var(--surface); cursor: pointer; }
        .chip.on { color: var(--surface); background: var(--ink); border-color: var(--ink); }
        .board-head { display: flex; flex-wrap: wrap; align-items: baseline; gap: 4px 10px; margin: 28px 0 4px; padding-bottom: 8px; border-bottom: 2px solid var(--ink); }
        .board-head h2 { margin: 0; font-size: 22px; }
        .board-head span { font-size: 13px; color: var(--muted); }
        .month { display: flex; align-items: center; gap: 10px; margin: 24px 0 10px; font-size: 12px; letter-spacing: .06em; text-transform: uppercase; color: var(--muted); }
        .month::after { content: ''; flex: 1; height: 1px; background: var(--border-strong); }
        .month span { font-weight: 400; letter-spacing: 0; text-transform: none; }
        .pill { display: inline-flex; align-items: center; height: 20px; padding: 0 8px; border-radius: 999px; font-size: 11px; font-weight: 600; white-space: nowrap; color: var(--ink-2); background: var(--sidebar); }
        .pill.k-dev { color: var(--blue); background: var(--blue-soft); }
        .pill.k-product { color: var(--violet); background: var(--violet-soft); }
        .pill.k-bug { color: var(--danger); background: var(--danger-soft); }
        .pill.k-find { color: var(--warning); background: var(--warning-soft); }
        .tag { display: inline-flex; align-items: center; height: 20px; margin-left: 6px; padding: 0 7px; border-radius: 6px; font-size: 11px; font-weight: 400; color: var(--ink-2); background: var(--sidebar); }
        .link { font: 600 12px var(--mono); color: var(--accent); text-decoration: none; overflow-wrap: anywhere; }
        a.link:hover { text-decoration: underline; }
        span.link { color: var(--muted); }
        .rows { margin: 0 0 12px; padding: 0; list-style: none; border: 1px solid var(--border); border-radius: 12px; background: var(--surface); overflow: hidden; }
        .row { display: grid; grid-template-columns: 96px minmax(0, 1fr) auto auto; gap: 12px; align-items: center; padding: 9px 14px; border-top: 1px solid var(--border); }
        .row:first-child { border-top: 0; }
        .date { font-size: 12px; color: var(--muted); font-variant-numeric: tabular-nums; }
        .name { font-weight: 500; }
        .card { position: relative; margin-bottom: 14px; border: 1px solid var(--border); border-radius: 12px; background: var(--surface); box-shadow: var(--shadow); overflow: hidden; break-inside: avoid; }
        .card::before { content: ''; position: absolute; inset: 0 auto 0 0; width: 4px; background: var(--muted); }
        .card.k-dev::before { background: var(--blue); }
        .card.k-product::before { background: var(--violet); }
        .card.k-bug::before { background: var(--danger); }
        .card.k-find::before { background: var(--warning); }
        .card h4 { margin: 0; padding: 14px 18px 6px 22px; font-size: 16px; line-height: 1.35; }
        .facts { display: flex; flex-wrap: wrap; align-items: center; gap: 6px 10px; margin: 0; padding: 0 18px 12px 22px; font-size: 12px; color: var(--muted); border-bottom: 1px solid var(--border); }
        .facts .tag { margin-left: 0; }
        .story { display: grid; grid-template-columns: 130px minmax(0, 1fr); margin: 0; padding: 4px 18px 4px 22px; }
        .story dt { padding: 12px 12px 12px 0; font-size: 11px; font-weight: 700; letter-spacing: .05em; text-transform: uppercase; color: var(--muted); border-top: 1px solid var(--border); }
        .story dd { margin: 0; padding: 10px 0; color: var(--ink-2); white-space: pre-wrap; overflow-wrap: anywhere; border-top: 1px solid var(--border); }
        .story dt:first-of-type, .story dd:first-of-type { border-top: 0; }
        .story dt.impact { color: var(--success); }
        .story dd.impact { color: var(--ink); font-weight: 500; }
        code { font: 12px var(--mono); padding: 1px 5px; border-radius: 5px; background: var(--sidebar); }
        .metrics { margin: 0 18px 16px 22px; border: 1px solid var(--border); border-radius: 10px; overflow: hidden; }
        .metric { display: grid; grid-template-columns: minmax(0, 1fr) auto; gap: 4px 16px; padding: 10px 14px; border-top: 1px solid var(--border); background: var(--sunken); }
        .metric:first-child { border-top: 0; }
        .metric .label { font-size: 13px; font-weight: 600; }
        .metric .values { font-size: 13px; font-variant-numeric: tabular-nums; }
        .metric s { color: var(--muted); }
        .metric b { color: var(--success); }
        .metric em { font-style: normal; font-weight: 600; color: var(--success); }
        .metric .note { grid-column: 1 / -1; font-size: 12px; color: var(--muted); }
        .empty, .foot { color: var(--muted); }
        .foot { margin-top: 32px; font-size: 12px; text-align: center; }
        @media (max-width: 760px) {
          .page { display: block; }
          .contents { display: none; }
          main { padding: 20px 16px 40px; }
          .row { grid-template-columns: minmax(0, 1fr) auto; }
          .row .date { grid-column: 1 / -1; }
          .story { grid-template-columns: 1fr; }
          .story dd { padding-top: 0; border-top: 0; }
        }
        @media print {
          body { background: #fff; }
          .page { display: block; max-width: none; }
          .contents, .tools { display: none !important; }
          main { padding: 0; }
          .card { box-shadow: none; }
          .month { break-after: avoid; }
          a.link::after { content: ' (' attr(href) ')'; font-weight: 400; }
        }
        """#

    static let script = #"""
        (function () {
          document.documentElement.classList.add('js');
          var search = document.querySelector('.search');
          var chips = Array.prototype.slice.call(document.querySelectorAll('.chip'));
          var tasks = Array.prototype.slice.call(document.querySelectorAll('.task'));
          var groups = Array.prototype.slice.call(document.querySelectorAll('.month-group, .board'));
          var filter = 'all';
          function matches(task, words) {
            if (filter === 'story' && !task.hasAttribute('data-story')) return false;
            if (filter.indexOf('kind:') === 0 && task.getAttribute('data-kind') !== filter.slice(5)) return false;
            var text = (task.getAttribute('data-text') || '').toLowerCase();
            return words.every(function (word) { return text.indexOf(word) !== -1; });
          }
          function apply() {
            var words = search ? search.value.toLowerCase().split(' ').filter(Boolean) : [];
            tasks.forEach(function (task) { task.hidden = !matches(task, words); });
            groups.forEach(function (group) { group.hidden = !group.querySelector('.task:not([hidden])'); });
          }
          chips.forEach(function (chip) {
            chip.addEventListener('click', function () {
              filter = chip.getAttribute('data-filter');
              chips.forEach(function (other) { other.classList.toggle('on', other === chip); });
              apply();
            });
          });
          if (search) search.addEventListener('input', apply);
        })();
        """#
}
