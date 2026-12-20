"""A virtual mouse for the hidden Sway, there until its input ends: without one the
seat has no pointer, and `swaymsg seat cursor` reaches no window. It also drags,
which `cursor set` does not: while a button is down, Sway tells no window of that."""
import os, socket, struct, sys, time
s = socket.socket(socket.AF_UNIX)
s.connect(os.path.join(os.environ["XDG_RUNTIME_DIR"], os.environ["WAYLAND_DISPLAY"]))
def send(obj, op, body): s.sendall(struct.pack("=II", obj, (8 + len(body)) << 16 | op) + body)
send(1, 1, struct.pack("=I", 2))  # wl_display.get_registry
send(1, 0, struct.pack("=I", 3))  # wl_display.sync: its answer ends the list
want, got, buf, done = b"zwlr_virtual_pointer_manager_v1", None, b"", False
while not done:
    buf += s.recv(65536)
    while len(buf) >= 8 and len(buf) >= struct.unpack("=I", buf[4:8])[0] >> 16:
        obj, word = struct.unpack("=II", buf[:8]); body, buf = buf[8:word >> 16], buf[word >> 16:]
        if obj == 2 and word & 0xFFFF == 0:
            name, n = struct.unpack("=II", body[:8])
            if body[8:8 + n - 1] == want: got = name
        done = done or obj == 3
text = want + b"\0" * (4 - len(want) % 4)
send(2, 0, struct.pack("=II", got, len(want) + 1) + text + struct.pack("=II", 1, 4))  # bind
send(4, 0, struct.pack("=II", 0, 5))  # create_virtual_pointer
for line in sys.stdin:  # "down", "up", "middle", "move DX DY", each answered once sent
    w, t = line.split(), int(time.time() * 1000) & 0xffffffff
    if w[0] == "move": send(5, 0, struct.pack("=Iii", t, int(float(w[1]) * 256), int(float(w[2]) * 256)))
    elif w[0] == "middle":
        for on in (1, 0): send(5, 2, struct.pack("=III", t, 274, on)); send(5, 4, b"")
    else: send(5, 2, struct.pack("=III", t, 272, w[0] == "down"))
    send(5, 4, b""); print("sent", flush=True)
