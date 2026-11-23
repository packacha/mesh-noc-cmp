#!/usr/bin/env python3
"""Collect pnrReport.txt from the Innovus reports (Phase 4 handout,
"Automatic Place and Route"). Students do this by hand; the TA flow uses
this script for the reference design.

usage: make_pnr_report.py [--top cardinal_cmp] [--out pnr/pnrReport.txt]

Sections, in the order of the handout:
  1. Pre-CTS setup timing summary  (timingReports/<top>_preCTS.summary[.gz])
  2. Post-CTS setup timing summary (timingReports/<top>_postCTS.summary[.gz])
  3. Post-CTS hold timing summary  (timingReports/<top>_postCTS_hold.summary[.gz])
  4. Post-route setup timing summary, the final design
                                   (timingReports/<top>_postRoute.summary[.gz];
                                    also <top>_postRoute_hold.summary[.gz]
                                    when PNR_POSTROUTE_HOLD=1 wrote it)
  5. Clock tree report             (clock_report/clock.report: tree summary,
                                    physical metrics, transitions, violations;
                                    clock_report/skew_groups.report: skew
                                    group summary = insertion delay and skew)
  6. Floorplan/Placement Information and Wire Length Distribution
                                   (summaryReport.rpt)
  7. Power of the routed design    (pnr/<top>_pnr.power, report_power)
"""
import argparse
import gzip
import os
import re


def read(path):
    for p in (path, path + '.gz'):
        if os.path.exists(p):
            if p.endswith('.gz'):
                return gzip.open(p, 'rt').read(), p
            return open(p).read(), p
    return None, path


def section(text, title, stop_titles=None):
    """Lines from a 'Title:' / '====' heading to the next heading."""
    lines = text.splitlines()
    out, on = [], False
    for i, l in enumerate(lines):
        is_head = (i + 1 < len(lines) and re.match(r'^=+\s*$', lines[i + 1]) and l.strip()
                   and not re.match(r'^=+\s*$', l))
        if is_head and on:
            break
        if is_head and l.strip().rstrip(':').startswith(title):
            on = True
        if on:
            out.append(l)
    return '\n'.join(out).rstrip() + '\n' if out else ''


def summary_block(text, title):
    m = re.search(r'^=+\s*\n%s\s*\n=+\s*\n(.*?)(?=^=+\s*\n|\Z)' % re.escape(title), text, re.S | re.M)
    return (title + '\n' + '=' * len(title) + '\n' + m.group(1).rstrip() + '\n') if m else ''


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--top', default='cardinal_cmp')
    ap.add_argument('--out', default='pnr/pnrReport.txt')
    ap.add_argument('--dir', default='.')
    a = ap.parse_args()
    d = a.dir
    out = []
    bar = '#' * 78

    def add(title, body, src):
        out.append(f'{bar}\n# {title}\n# source: {src}\n{bar}\n')
        out.append(body if body else '(missing)\n')
        out.append('\n')

    tr = os.path.join(d, 'timingReports')
    t, p = read(os.path.join(tr, f'{a.top}_preCTS.summary'))
    add('1. Pre-CTS setup timing (timeDesign -preCTS)', t, p)
    t, p = read(os.path.join(tr, f'{a.top}_postCTS.summary'))
    add('2. Post-CTS setup timing (timeDesign -postCTS)', t, p)
    t, p = read(os.path.join(tr, f'{a.top}_postCTS_hold.summary'))
    add('3. Post-CTS hold timing (timeDesign -postCTS -hold, after hold fixing)', t, p)
    t, p = read(os.path.join(tr, f'{a.top}_postRoute.summary'))
    add('4. Post-route setup timing of the final design (timeDesign -postRoute)', t, p)
    t, p = read(os.path.join(tr, f'{a.top}_postRoute_hold.summary'))
    if t:
        add('4b. Post-route hold timing (timeDesign -postRoute -hold)', t, p)

    t, p = read(os.path.join(d, 'clock_report', 'clock.report'))
    body = ''
    if t:
        for title in ('Clock Tree Summary', 'Summary across all clock trees',
                      'Physical metrics across all clock trees', 'Transition distribution',
                      'Count of violations across all clock trees'):
            body += section(t, title) + '\n'
    t2, p2 = read(os.path.join(d, 'clock_report', 'skew_groups.report'))
    if t2:
        body += section(t2, 'Skew Group Summary') + '\n'
    add('5. Clock tree synthesis (report_ccopt_clock_trees, report_ccopt_skew_groups)', body,
        f'{p}, {p2}')

    t, p = read(os.path.join(d, 'summaryReport.rpt'))
    body = ''
    if t:
        body = summary_block(t, 'Floorplan/Placement Information') + '\n' + \
            summary_block(t, 'Wire Length Distribution')
    add('6. Design summary (summaryReport): floorplan/placement and wire length', body, p)

    t, p = read(os.path.join(d, 'pnr', f'{a.top}_pnr.power'))
    body = ''
    if t:
        keep = []
        for line in t.splitlines():
            if re.match(r'\s*\*\s*Power Units|\s*\*\s*(Sequential Element|Primary Input) Activity', line) or \
                    re.match(r'Total (Internal|Switching|Leakage) Power:|Total Power:', line):
                keep.append(line)
        body = '\n'.join(keep) + '\n'
    add('7. Power of the routed design (report_power)', body, p)

    os.makedirs(os.path.dirname(a.out) or '.', exist_ok=True)
    open(a.out, 'w').write(''.join(out))
    print(f'{a.out} written')


if __name__ == '__main__':
    main()
