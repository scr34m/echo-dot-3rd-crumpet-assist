# Echo Dot C78MP8 (Crumpet) — test pad map

Measured on the component (top) side.

| Pad | Function | Measured |
|-----|----------|----------|
| TM1 | GND | — |
| TM3 | GND | — |
| TM4 | USB Debug Data− (D−) / write wire | 0 V |
| TM5 | USB Debug Data+ (D+) / green wire | 3.49 V |
| TM6 | — | 1.9 V |
| TM51 | 12 V in | 12 V |
| TM45 | UART TX | — |
| TM44 | UART RX | — |

## Physical layout

```
[TM51] [TM1] [TM6]
[TM3 ] [TM4] [TM5]
```

## Notes

- UART: see [uart.md](uart.md) (TM45/TM44, 921600 8N1, cross TX↔RX).
- USB: D+/D−/GND only; VBUS not required (power from the Dot's own 12 V).
  Host wiring is **straight** (D+→D+, D−→D−), unlike UART's crossed TX/RX.
- The TM5 (D+) and TM45 (TX) pads are thin factory pogo-probe points and lift
  easily — solder with care and add strain relief.
