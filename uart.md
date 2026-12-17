# Echo Dot C78MP8 (Crumpet) — UART console

| Setting | Value |
|---------|-------|
| TX pad | **TM45** |
| RX pad | **TM44** |
| Baud | **921600 8N1** |
| Console | `ttyMT0` (GPIO 62/63) |
| Adapter | 3.3 V USB-UART — **never 5 V on RX** |
| Wiring | cross TX ↔ RX, share GND; VBUS not needed |

## Read + capture boot log (macOS / picocom)

```bash
picocom -b 921600 /dev/tty.usbserial-0001 --imap lfcrlf -g echo_boot.log
```

- Exit: `Ctrl-A` then `Ctrl-X`.
- `-g` **truncates the file on each start** — copy it out between runs.
- Find the port if different:

```bash
ls /dev/tty.usbserial-* /dev/tty.usbmodem*
```

See [pins.md](pins.md) for the full test-pad map and [boot-log.md](boot-log.md)
for the captured boot readout.
