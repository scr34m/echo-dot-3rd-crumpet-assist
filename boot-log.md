# Echo Dot C78MP8 (Crumpet) — UART boot log readout

Source: stock UART console capture (`echo_boot.log`, TM45 = TX, 921600 8N1).
Read-only; no persistent modification.

**Device:** the live mainboard, **MEID `18 90 4F 57 / 96 A0 8A AC / B4 6B E0 8E /
6F 7F 8A E1`**. (The raw capture also held a stale boot from the old scrapped
board — discarded.)

## Facts

| Item | Value |
|------|-------|
| SoC / hardware | MT8167, `secure_cpu=1` |
| Preloader (PL3) | `9eb982d-20231103_072325` — **2023 era** |
| LK (fastboot) | `6f7225e-20230407_002912` |
| Secure boot | active — prod key (RSA2048 / PKCS#1 PSS / AES128CBC) |
| Anti-rollback | PL/TEE/LK fuse + sw version `1`, all checks passed |
| verifiedbootstate | `green` |
| unlocked_kernel | `false` (prod=1, selinux=enforce, veritymode=enforcing) |
| tee1 / tee2 active | 0 / 0 |
| Active slot | `_a` (Slot 0 priority 15, successful boot 1, recovery tries 0) |
| Boot Ctrl | magic `0x42424100`, version 1 |
| Boot reason / mode | `power_key` / 0 |
| DRAM | type 4 (LPDDR), 1560 MHz, 16-bit, board ID 0x0 |
| Kernel | 4.4.22+ SMP, console `ttyMT0,921600n1` (GPIO 62/63) |

## Unlock-relevant lines

- `[BLDR] Tool connection is unlocked` — the preloader download/tool connection
  is **open** (DA channel not fully locked).
- `amzn_verify_onetime_unlock_code: Verify one time unlock cert fail, ret = -5`
  — the LK has an **Amazon one-time-unlock path**; it only fails because no
  valid signed cert is present. This is the ericfri-style unlock angle.

## Full kernel cmdline

```
console=tty0 console=ttyMT0,921600n1 earlycon=uart8250,mmio32,0x11005000
vmalloc=496M androidboot.hardware=mt8167 androidboot.secure_cpu=1
androidboot.unlocked_kernel=false androidboot.pl_version=0x0001
androidboot.tee_version=0x0001 androidboot.lk_version=0x0001 androidboot.prod=1
androidboot.pl_build_desc=9eb982d-20231103_072325
androidboot.lk_build_desc=6f7225e-20230407_002912
androidboot.verifiedbootstate=green bootopt=64S3,32N2,32N2
veritykeyid=id:f3530e18f64d11fc25eb2dd762979f078de990bf
androidboot.selinux=enforce androidboot.veritymode=enforcing
androidboot.slot_suffix=_a rootwait ro init=/init
ubi.mtd=persist,4096,4,0 ubi.mtd=userdata,4096,20,1 skip_initramfs
ubi.block=1,0 root=/dev/dm-0
dm="system none ro,0 1 android-verity /dev/ubiblock1_0"
printk.disable_uart=1
```

## Assessment

**2023 era** (`20231103`) — the cohort targeted by both research repos. Safe path
is **RAM-only TWRP + full verified NAND backup** first; persistence only after,
via a per-unit patch (oswaldwo), never a blind 2021 donor flash. See
[FINDINGS.md](FINDINGS.md) for the full profile and [compare-repos.md](compare-repos.md)
for the match against the research repos.
