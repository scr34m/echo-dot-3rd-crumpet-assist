# Echo Dot C78MP8 (Crumpet) - unit profile & bootchain assessment

Board: **C78MP8** (MDK MB-18 W, marking 3219 / 61408). SoC family MT8167.
Evidence source: stock UART boot log (TM45 = TX, 921600 8N1). No persistent
modifications performed. RAM-only / read-only so far.

Target: the live mainboard, **MEID `18 90 4F 57 …`**, **2023 era** (`20231103`).
(An earlier board was scrapped; it is no longer tracked here.)
Full capture readout: [boot-log.md](boot-log.md). Pads: [pins.md](pins.md),
UART: [uart.md](uart.md). Match against the research repos:
[compare-repos.md](compare-repos.md).

## Confirmed from the boot log

| Item | Value |
|------|-------|
| Preloader (PL3) build | `9eb982d-20231103_072325` — **2023 era** |
| LK build | `6f7225e-20230407_002912` |
| PL_VERSION | `0.1.00` |
| Boot Ctrl version | 1 |
| Anti-rollback (PL/TEE/LK fuse + sw) | **0x1**, all checks passed |
| Secure boot | active — LK authenticated with **prod key** (RSA2048 / PKCS#1 PSS / AES128CBC) |
| verifiedbootstate | `green` |
| unlocked_kernel | `false` (prod=1, selinux=enforce, veritymode=enforcing) |
| tee1 active / tee2 active | 0 / 0 |
| MEID (real, not dummy) | `18 90 4F 57` `96 A0 8A AC` `B4 6B E0 8E` `6F 7F 8A E1` |
| Tool connection | "unlocked" (token channel answers) |
| Active slot | `_a` |
| Kernel | 4.4.22+ SMP, hardware=mt8167, secure_cpu=1 |
| Boot reason / mode | power_key / 0 |

## Still to determine (physical / zero-risk tests)

- **SoC date code** — read off the chip. `~1949` cohort has BROM; `~2034`/G090 cohort does not.
- **NAND chip** — read markings (Macronix MX30LF4G28AD vs Toshiba TC58NVG2S0HBAI4).
- **BROM presence** — hold Action button at power-on, watch USB VID:PID:
  - `0bb4:0c01` = stock LK fastboot (expected).
  - `0e8d:0003` = BROM download mode (rescue path exists).
  - `0e8d:2000` = preloader USB (DA is signature-gated, SEND_DA -> 0x2001).

## Assessment

This is a **2023-era unit** — the cohort both research repos target. Every
security-relevant field matches their verified profile; see
[compare-repos.md](compare-repos.md) for the field-by-field match.

**BROM is not the gate.** oswaldwo/twrp-device-amazon-echo-mt8167 provides a
**BROM-free** route: a USB overflow against the **locked LK Fastboot** (entered
by holding Action while applying power) that boots TWRP in **RAM** and is fully
reversible by a power cycle. It gates on our exact LK `6f7225e-20230407_002912`
and hardware-qualified on a **G090 (no-BROM) unit**. A missing BROM is therefore
not fatal — it is only a bonus rescue path.

**A blind 2021-donor amonet flash still bricks a 2023 unit** (era-mismatched
TEE-auth keys). The safe persistence route generates a **per-unit** patch from
this unit's own captured bootchain plus two signed Fire OS 6.5.4.8
(`NS6548/3252`) donor parts, with full backup and verified rollback.

**Safe directions:**
1. RAM-only first: Action+power → LK Fastboot, `run_crumpet_fastboot.py --check`
   then `--execute` to RAM-boot TWRP. Nothing written to NAND. Fully reversible.
2. Full dual-read SHA-256 NAND backup from that RAM-TWRP (`backup_device.py`).
3. Persistence only after, via `install_bootchain.py` (per-unit patch,
   `--dummy-meid`). **Experimental** — only one unit qualified so far.

## Status

- [x] UART console up on the live board, stock boot log captured, 2023 era.
- [x] Profile matched against both research repos ([compare-repos.md](compare-repos.md)).
- [x] USB test-pad data path works; **LK Fastboot `0bb4:0c01` reached**.
- [x] **BROM `0e8d:0003` present** — bonus rescue path confirmed.
- [ ] SoC date code + NAND chip read.
- [ ] Installer Mode 0 (read-only): `device-report.txt` + full verified NAND backup.
- [ ] Persistence decision (per-unit patch) — only after the backup.

Procedure: [install-guide.md](install-guide.md).

## USB access (fastboot / BROM) — test pad map

Donut (2018 Echo Dot 3) documented mapping, reported wired the same on crumpet:

| Pad | USB signal |
|-----|-----------|
| TM3 | GND |
| TM4 | D- |
| TM5 | D+ |

- Pads are on the **component (top) side** — same side as the TM45 UART pad.
- **VBUS not required**: power the Dot from its own DC adapter the whole time;
  connect only D+/D-/GND to the host. (Some connect VBUS for host-detect; optional.)
- Host wiring is **straight** (D+ to D+, D- to D-), unlike UART's crossed TX/RX.
- Confirm each pad with a continuity probe before relying on it (community map,
  not a datasheet).

USB IDs to watch for (Action button held while applying power):
- `0bb4:0c01` = stock LK fastboot (expected on this unit).
- `0e8d:0003` = BROM download mode (rescue path; cohort-dependent, may be absent).
- `0e8d:2000` = preloader USB.

## Operational caution

- **Keep the Dot offline** (no Alexa/account setup): an OTA update can bump the
  build and close the unlock window.
- Solder D+/D-/GND solidly (not pogo) before the NAND backup — the dual-pass
  dd dump must not drop mid-transfer.
