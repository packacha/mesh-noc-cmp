import fileinput
import re

src = "".join(fileinput.input())

header = re.search(r"\bmodule\b.*?\);", src, re.DOTALL).group(0)

module_name = re.search(r"module (.*?)\(", src).group(1)
print("/////////////////////////////////////////////////////////////////\n//       testbench: tb_{module_name}.v\n/////////////////////////////////////////////////////////////////")
print("`timescale 1ns/1ps")
print("module tb_{module_name};\n")

header = re.sub(r"//.*", "", header)          # strip comments first
portlist = re.search(r"\((.*?)\);", header, re.DOTALL).group(1)

decl = re.compile(r"^(?:(input|output|inout)\s+)?(?:(reg|wire)\s+)?(\[[^\]]+\])?\s*(\w+)$")

ports = []
direction, kind, width = None, None, ""
for tok in portlist.split(","):
    tok = " ".join(tok.split())               # collapse newlines/extra spaces
    if not tok:
        continue
    m = decl.match(tok)
    if m.group(1):                            # new declaration: reset the carried fields
        direction, kind, width = m.group(1), m.group(2), m.group(3) or ""
    ports.append((direction, kind, width, m.group(4)))

for direction, kind, width, name in ports:
    tb_type = "reg" if direction == "input" else "wire"
    print(f"\t{tb_type} \t   {name};") if width == '' else print(f"\t{tb_type} {width} {name};")

print ("\n\tinitial begin\n\tend\n\n\talways begin\n\tend\n\n\tinitial begin\n\t\t$dumpfile(\"tb_{module_name}.vcd\");\n\t\t$dumpvars(0, tb_{module_name});\n\t\t$monitor($time,"",);\n\t\t#20 $finish;\n\tend\n")

conns = [f"\t\t.{name}({name})" for direction, kind, width,name in ports]
print(f"\t{module_name} DUT (")
print(",\n".join(conns))
print("\t);")
print("endmodule")