# This device vs. the two research repos

Comparison of **this board** (the live mainboard, MEID `18 90 4F 57 …`, 2023 era)
against:

- **Manantra/echo-dot-crumpet-research** — binary/static research, cautious,
  BROM/DA/amonet-focused. Verdict (STATUS 2026-10-14): *"No proven persistent
  unlock, root or TWRP for Crumpet."*
- **oswaldwo/twrp-device-amazon-echo-mt8167** — an actual **BROM-free** TWRP
  RAM-boot + experimental persistent installer, gated to our exact LK.

## Field-by-field match

| Axis | This board | Repos say | Match |
|------|-----------|-----------|:---:|
| Preloader build | `20231103_072325` | Manantra: exact 2023 build verified from 2025 OTAs; same build on 3 reported device dumps | ✅ |
| LK build | `6f7225e-20230407_002912` | oswaldwo installer **gates exactly this LK**; Manantra: 237568 B, bit-identical across 2024/2025 | ✅ |
| Secure boot / prod / green | yes | both assume locked production unit | ✅ |
| unlocked_kernel | `false` | oswaldwo `--check` reads lock state `false` | ✅ |
| Anti-rollback | fuse+sw `1` | Manantra: ARB bypass sites **unproven**; oswaldwo: checks two rollback words, donor preloader owns try/fallback | ✅ |
| One-time unlock | `Verify one time unlock cert fail, ret = -5` | Manantra LK disasm + no-alexa wiki report the **identical** string and `ret = -5` | ✅ |
| DRAM | type 4, 1560 MHz, 16-bit, **256 MiB single rank** | oswaldwo: *"qualified ATAG memory profile is one 256 MiB rank"* | ✅ |
| Active slot | `_a` | oswaldwo follows native A/B metadata | ✅ |
| NAND cmdline | `ubi.mtd=persist,4096,4,0` / `userdata,4096,20,1` | oswaldwo uses Crumpet PVT NAND geometry; Manantra nand-layout | ✅ |
| `[BLDR] Tool connection is unlocked` | present | Manantra: download/DA channel; some units Preloader-USB only | ⚠ info |
| BROM (`0e8d:0003`) | **unknown — test pending** | Manantra: critical, only some units have it; oswaldwo: **not required** | ❓ |

**This board is a textbook 2023 Crumpet.** Every security-relevant field matches
the repos' verified profile for the locked 2023 unit.

## The key resolution: BROM is not the gate

Earlier worry was that a no-BROM unit has no rescue path (Manantra's whole
BROM/DA/amonet line keeps failing before Download-Agent stage 2). **oswaldwo's
method sidesteps this entirely:**

- It is a **USB overflow against the locked LK Fastboot**, reached by holding
  **Action while applying power** — not BROM, not a Download Agent.
- It downloads TWRP to **RAM** and jumps to it. Power cycle = stock. Fully
  volatile and reversible.
- *"No BROM access is needed."* It even hardware-qualified on test unit
  **`G090XG10010701FP`** (2026-11-17) — a **G090** unit, i.e. the cohort that
  has **no BROM**. So our (likely) lack of BROM is **not fatal**.

BROM only matters as an extra rescue path; the primary route doesn't use it.

## The two persistence angles differ

- **Manantra**: documents that 2023 build strings match 2025-OTA binaries, that
  GFH security records are byte-identical across eras, and that one-time-unlock
  handlers exist — but proves **no** working unlock. The 2021-era fixed-donor
  amonet flash is the one that hard-bricks 2023 units (era-mismatched TEE keys).
- **oswaldwo**: generates a **per-unit** patch from *this unit's own captured
  bootchain* (`brhgptpl_0`, TEE1) plus **two signed Fire OS 6.5.4.8
  (`NS6548/3252`) donor parts** fetched from Amazon's official OTA, with full
  Boot0/TEE1 backup and verified rollback. This is the era-aware approach the
  earlier post-mortem was asking for — **not** a blind 2021 donor flash.

## What to do, in order (new board)

1. **RAM-only, zero-risk first.** Hold Action + power → LK Fastboot. Run
   `tools/run_crumpet_fastboot.py --check` → it should report `product=CRUMPET`,
   lock `false`, LK `6f7225e-20230407_002912` (matches us). Then `--execute` to
   boot TWRP in RAM.
2. **Full verified NAND backup** from that RAM-TWRP (`tools/backup_device.py`) —
   streams every `/proc/mtd` partition with dual-read SHA-256. Keep it private
   (contains identity + user data).
3. **BROM button test** (`0e8d:0003`?) — *optional*, just to know if an extra
   rescue path exists. Not a blocker either way.
4. **Persistence only after 1–2 succeed**, via `install_bootchain.py`
   (`--dummy-meid`, donor parts, per-unit patch). **Experimental**: only one
   unit (`G090…FP`) is hardware-qualified so far; do not disconnect power mid-write.

## Caveats (straight from the repos)

- Persistent install is **experimental / single-unit qualified** — treat our
  board as a new, unqualified unit.
- `--dummy-meid` (`EchoMuseDummyID1`) passed Alexa/audio on *one* Dot, not a
  universal guarantee.
- Original MEID capture is **not qualified** — don't rely on carrying the real
  MEID.
- Manantra's cryptographic reality still stands: no signature/anti-rollback
  bypass is proven, so stay on the RAM-only path until the backup exists.

See [boot-log.md](boot-log.md) for this board's capture and [FINDINGS.md](FINDINGS.md)
for the full profile.
