sigs = [("input",  "",                   "pesi"),
        ("output", "",                   "peri"),
        ("input",  "[PACKET_SIZE-1:0]",  "pedi"),
        ("output", "",                   "peso"),
        ("input",  "",                   "pero"),
        ("output", "[PACKET_SIZE-1:0]",  "pedo"),
        ("output", "",                   "polarity")]

ports = ["    input                    clk",
         "    input                    reset"]
for n in range(16):
    for d, w, s in sigs:
        ports.append(f"    {d:<7}{w:<18}node{n}_{s}")

print("module gold_mesh_4x4 #(parameter PACKET_SIZE = 64) (")
print(",\n".join(ports))
print(");")
print()
print("    // router instances and wiring go here")
print()
print("endmodule")
