# Echo Dot C78MP8 (Crumpet) — install procedure (this board)

Target: the live mainboard (2023 era, MEID `18 90 4F 57 …`). Primary method:
**Devily0204/echo-mt8167-installer** — a BROM-free mini-Linux RAM recovery +
cross-platform host installer. Do the read-only steps first; nothing is written
to NAND until step 7.

Related docs: [pins.md](pins.md) · [uart.md](uart.md) · [boot-log.md](boot-log.md)
· [compare-repos.md](compare-repos.md). Scripts: [scripts/usb-poll.sh](scripts/usb-poll.sh).

## 0. Verified on this board

- [x] UART console, 2023 era (`20231103` preloader, `6f7225e-20230407` LK).
- [x] USB test-pad **data path** works (preloader USB `0e8d:2000` seen).
- [x] **LK Fastboot `0bb4:0c01` reached** via Action + power.
- [x] **BROM `0e8d:0003` present** — bonus rescue path (many units lack it).
- [x] Profile matches the research repos (see compare-repos.md).

Evidence: [scripts/test-1-datapath.log](scripts/test-1-datapath.log),
[scripts/test-2-fullchain.log](scripts/test-2-fullchain.log).

## 1. USB test-pad wiring

Solder a stripped USB data cable to the mainboard test pads (same map the
installer README uses):

| USB | Pad |
|-----|-----|
| D+ (green) | `TM5` |
| D− (white) | `TM4` |
| GND (black) | `TM1` |
| +5V (red) | **do not connect** — power the Dot from its own adapter |
| UART (optional debug) | `TM45` = RX, screw pad = GND |

Solder solidly and add strain relief (nail polish). Host wiring is **straight**
(D+→D+, D−→D−), unlike UART's crossed TX/RX.

## 2. Verify USB enumeration (zero risk)

Run the monitor (fast, ioreg-based; no driver needed — macOS enumerates the
device regardless):

```bash
./scripts/usb-poll.sh
```

- **Normal power-on (no button)** → a brief `0e8d:2000` → data path works.
- **Action held + power** → chain to `0bb4:0c01` (and possibly `0e8d:0003` BROM).

## 3. macOS toolchain

```bash
brew install libusb
```

`adb`/`fastboot` are in `…/Android/sdk/platform-tools/` — put that on `PATH`, or
pass `--adb <path>` to the wizard. On macOS do **not** pass `--libusb-dir` and do
**not** use Zadig (those are Windows-only).

## 4. Download the installer

`crumpet-twrp-fastboot.zip` is retired. The current package is
**`echo-mt8167-installer.zip`** — the prebuilt RAM recovery is inside it (no build
needed; donor OTA parts are fetched on first run).

Work inside the project's `installer/` folder (it is git-ignored — the bundle and
any backups must never be committed):

```bash
mkdir -p installer && cd installer && curl -L -O https://github.com/Devily0204/echo-mt8167-installer/releases/download/v1.0.2/echo-mt8167-installer.zip -O https://github.com/Devily0204/echo-mt8167-installer/releases/download/v1.0.2/echo-mt8167-installer.zip.sha256
```

```bash
cd installer && shasum -a 256 -c echo-mt8167-installer.zip.sha256
```

```bash
cd installer && unzip -o echo-mt8167-installer.zip -d bundle
```

Releases page: https://github.com/Devily0204/echo-mt8167-installer/releases

## 5. Enter Fastboot

1. Unplug the Dot (12 V off).
2. USB cable connected to the Mac.
3. **Hold Action**, then apply 12 V, keep holding until `0bb4:0c01` appears.

## 6. First run — Mode 0: Backup & diagnostics (READ-ONLY)

The safe milestone. True read-only: `echo.readonly=1`, no UBI attach, **zero NAND
writes**.

```bash
cd installer/bundle && ./install-echo.sh
```

Choose **Backup & diagnostics only** (`--backup-only`). It captures
`device-report.txt` (fastboot getvar, LK, board/IDME, GPT/TEE/boot, `/proc/mtd`)
and lets you take a **Full partition backup** (or a sanitized Privacy backup).

Keep any full backup **private** — it contains device identity, credentials and
userdata. Never commit `private-backups/` to git.

## 7. Later — write modes (only after a verified backup)

- **Mode 2** bootchain-only — installs/verifies bootchain support, leaves
  Boot/System/Userdata untouched.
- **Mode 1** bootchain + Boot/System images (e.g. EchoMuse) into the inactive slot.
- **Mode 3** FireOS Root-ADB — enables ADB on stock FireOS without touching
  system/userdata.

Warnings (from the installer README):
- **Keep power connected during NAND writes** — power loss mid-write can brick.
- Persistence is **experimental** and uses a per-unit patch; back up first.
- A blind 2021-donor amonet flash still bricks a 2023 unit — do not use it.

## Safety

- Keep the Dot **offline** (no Alexa/account) — an OTA can bump the build and
  close the unlock window.
- BROM present here = an extra rescue path, but still take the full backup first.
- Never commit backups or generated per-device firmware.
