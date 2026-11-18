"""report.md -> report.html (then Word makes report.docx and report.pdf).
   python report_src/build_report.py
Fills SAMPLE_TABLE (from the sample fill files and dumps/), MUTATION_TABLE
(report_src/mutation.md) and NCSIM_RESULTS (report_src/ncsim.md)."""
import html, os, re

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)


def fields(v):
    return dict(vc=v >> 63, dx=(v >> 60) & 3, dy=(v >> 58) & 3, hop=(v >> 48) & 0xFF,
                src=(v >> 32) & 0xFFFF, pay=v & 0xFFFFFFFF)


def sample_table():
    rows = ["| Node (x,y) | MEM[0] right | MEM[1] lower | MEM[2] opposite | received from (MEM[5-7]) |", "|---|---|---|---|---|"]
    for n in range(16):
        words = [l.split("//")[0].strip() for l in open(os.path.join(ROOT, f"cmp_test.dmem.{n}.fill"))]
        words = [int(w, 16) for w in words if w]
        cells = []
        for i in range(3):
            f = fields(words[i])
            cells.append(f"to {4 * f['dy'] + f['dx']} ({f['dx']},{f['dy']}), vc {f['vc']}, hop {f['hop']:02X}, src {f['src']}")
        dump = open(os.path.join(ROOT, "dumps", f"cmp_test.dmem.{n}.dump")).read().splitlines()
        got = [str(fields(int(dump[i].split(":")[1].strip(), 16))["src"]) for i in (5, 6, 7)]
        rows.append(f"| {n} ({n % 4},{n // 4}) | " + " | ".join(cells) + " | " + ", ".join(got) + " |")
    return "\n".join(rows)


def inline(t):
    t = html.escape(t, quote=False)
    t = re.sub(r"`([^`]+)`", r"<code>\1</code>", t)
    t = re.sub(r"\*\*([^*]+)\*\*", r"<b>\1</b>", t)
    return t


def md_to_html(lines):
    body, i = [], 0
    while i < len(lines):
        l = lines[i]
        if l.startswith("```"):
            j = i + 1; buf = []
            while not lines[j].startswith("```"):
                buf.append(html.escape(lines[j])); j += 1
            body.append("<pre>" + "\n".join(buf) + "</pre>"); i = j + 1; continue
        m = re.match(r"!\[\]\((.+)\)", l)
        if m:
            src = os.path.join(HERE, m.group(1)).replace("\\", "/")
            body.append(f"<p class='fig'><img src='file:///{src}' width='960'></p>"); i += 1; continue
        m = re.match(r"(#+) (.*)", l)
        if m:
            k = len(m.group(1)); body.append(f"<h{k}>{inline(m.group(2))}</h{k}>"); i += 1; continue
        if l.startswith("|"):
            rows = []
            while i < len(lines) and lines[i].startswith("|"):
                cells = [c.strip() for c in lines[i].strip().strip("|").split("|")]
                if not all(re.fullmatch(r"-+", c) for c in cells if c):
                    rows.append(cells)
                i += 1
            h = "<tr>" + "".join(f"<th>{inline(c)}</th>" for c in rows[0]) + "</tr>"
            b = "".join("<tr>" + "".join(f"<td>{inline(c)}</td>" for c in r) + "</tr>" for r in rows[1:])
            body.append(f"<table border='1' cellspacing='0' cellpadding='3'>{h}{b}</table>"); continue
        if re.match(r"\s*- ", l):
            items = []
            while i < len(lines) and (re.match(r"\s*- ", lines[i]) or (lines[i].startswith("  ") and lines[i].strip())):
                if re.match(r"\s*- ", lines[i]):
                    items.append(inline(re.sub(r"^\s*- ", "", lines[i])))
                else:
                    items[-1] += " " + inline(lines[i].strip())
                i += 1
            body.append("<ul>" + "".join(f"<li>{x}</li>" for x in items) + "</ul>"); continue
        if l.strip():
            para = [l]; i += 1
            while i < len(lines) and lines[i].strip() and not re.match(r"(#|\||```|!\[|\s*- )", lines[i]):
                para.append(lines[i]); i += 1
            body.append(f"<p>{inline(' '.join(para))}</p>"); continue
        i += 1
    return "".join(body)


def main():
    text = open(os.path.join(HERE, "report.md"), encoding="utf-8").read()
    text = text.replace("SAMPLE_TABLE", sample_table())
    for key, fn in (("MUTATION_TABLE", "mutation.md"), ("NCSIM_RESULTS", "ncsim.md")):
        p = os.path.join(HERE, fn)
        text = text.replace(key, open(p, encoding="utf-8").read().strip() if os.path.exists(p) else f"[{key} missing]")
    lines = text.splitlines()
    title = re.sub(r"^# ", "", lines[0])
    css = ("body{font-family:Calibri,sans-serif;font-size:10.5pt} h1{font-size:17pt} h2{font-size:14pt;margin-top:14pt}"
           " h3{font-size:12pt;margin-top:10pt} th,td{border:1px solid #808080;font-size:9pt;vertical-align:top}"
           " th{background:#e7e6e6} code,pre{font-family:Consolas,monospace;font-size:9pt} pre{background:#f2f2f2}"
           " p.fig{text-align:center;margin:6pt 0 2pt 0}")
    doc = (f"<html><head><meta charset='utf-8'><title>{html.escape(title)}</title><style>{css}</style></head><body>"
           + md_to_html(lines) + "</body></html>")
    out = os.path.join(HERE, "report.html")
    open(out, "w", encoding="utf-8").write(doc)
    print("wrote", out)


if __name__ == "__main__":
    main()
