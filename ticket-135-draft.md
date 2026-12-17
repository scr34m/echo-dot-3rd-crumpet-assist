Another working **C78MP8 (crumpet)** data point — and a **macOS (Apple Silicon)** angle.

**Hardware / entry:** Echo Dot 3rd gen refresh, board C78MP8. Fastboot-only path
(`0bb4:0c01`); BROM (`0e8d:0003`) is *also* present on this unit. USB soldered to
the test pads (D+→TM5, D-→TM4, GND→TM1).

**Profile (matches the other crumpets here):** product `CRUMPET`,
LK `6f7225e-20230407_002912`, PL `9eb982d-20231103_072325`,
anti-rollback TEE/LK/PL `0x0001`, secure yes, prod 1, unlocked false,
`ram_recovery_supported=True`, active slot A.

**Tool:** `Devily0204/echo-mt8167-installer` v1.0.2, run on **macOS (arm64)** —
most reports here are Linux.

**Done so far:** Action+power → fastboot, RAM recovery booted, **Mode 0**
full verified NAND backup + `device-report.txt`. Then **Mode 3 (`--root-adb`)**:
bootchain (`tee1` blocks 0-4,11 + `brhgptpl_0`, NS6548/3252 donor) + `boot_a`
Root-ADB patch, **every region write read back and verified**. Slot A patched in
place, slot B untouched; System and Userdata not modified.

**Result — root confirmed over USB ADB:** device shows up authorized,
`adb shell id` → `uid=0(root) ... context=u:r:su:s0`,
`getprop ro.product.device` → `crumpet`, SELinux **Enforcing**,
build `Amazon/crumpet/crumpet:6.0/NS65751/8888N:user/... release-keys` (FireOS 6.0),
active slot `_a`. This unit was already on `NS65751/8888N`, so **no OTA was needed**
before the install.

**Two macOS issues hit and fixed** (PR to the installer: `scr34m/echo-mt8167-installer`):

1. `install_echo.py` ran the PyUSB fastboot probe with a Python that didn't have
   `pyusb` yet, and only installed `pyusb` *after* a successful detection →
   "Cannot see the Crumpet Fastboot USB device (`0bb4:0c01`)" on a device that
   was actually present and fully accessible via libusb. Fix: ensure `pyusb`
   before the macOS probe, not after.
2. `keystone-engine` was not importable on **Python 3.12+ / macOS arm64**:
   - it imports `distutils` (removed in 3.12) → needs `setuptools`;
   - the wheel ships no arm64 `libkeystone` → `brew install keystone` and
     symlink `libkeystone.dylib` into the `keystone` package dir (where
     `keystone.py` searches).

Happy to share the redacted `device-report.txt` if useful.

---

**Update — hassmic built, system image repacked and verified on NS65751** (not flashed yet),
from macOS + Docker, against the open crumpet PR (#380).

**NS65751 is compatible with the port (built for NS65741), confirmed two ways:**

- *Probe hashes* vs `devices/crumpet/probe.md5`: `libmixerAPI.so`, `libasp.so`, `bin/mixer`
  **match**; `libpryon.so` and `bin/PuffinApp` differ (NS65751's). PuffinApp is irrelevant
  (hassmic replaces it).
- *ABI symbol check* (the one that matters, since the Makefile links with
  `--unresolved-symbols=ignore-in-shared-libs`, so a clean link proves nothing): every Pryon
  symbol `hassmic`/`pryon_test` reference is exported by this device's own `libpryon.so` —
  **0 of 12 missing** (3529 exported). So `libpryon` differs byte-wise but is ABI-compatible;
  building against the device's own `/system/lib` links and should run.

**Small things that needed adapting for NS65751 / this unit (candidate fixes for `devices/crumpet`):**

1. **Firmware gate.** `INSTALL=twrp-ubi` has no `HASSMIC_FIRMWARE_OK` escape (that path only
   exists for `INSTALL=running`), and the probe differs, so `device_check_firmware` hard-stops on
   NS65751. Worked around by setting `FIRMWARE_ID=NS65751` in `device.conf` (correct for this unit).
2. **`SYSTEM_UBI_DEV` is slot-specific.** `device.conf` hardcodes `/dev/block/ubiblock1_1`, but the
   running system is whichever slot is active — here slot A = `/dev/ubiblock1_0` (from
   `/proc/mounts`). Reading the active node from `/proc/mounts` would make the dump slot-agnostic.

**`scripts/install-system-ubi.sh` + squashfs-tools (candidate fixes):**

3. **Pseudo-file format.** The script writes its `mksquashfs` pseudo list in the lower-case
   `d`/`f`/`x` form. **squashfs-tools 4.5 (Ubuntu 22.04) rejects it**; **4.6.1 (24.04) accepts it**.
4. **Pre-flight false negative.** The `sudo -n unsquashfs -version` guard fails because
   `unsquashfs -version` **exits 1 on squashfs-tools ≥ 4.5** (prints the version, then reports no
   filesystem arg), even though the tool works.

**macOS/Docker angle (for anyone else on a Mac):** the repack's `unsquashfs -xattrs` /
`mksquashfs` must run in a **privileged Linux container** *and* extract onto a **Linux filesystem**
(not a bind-mounted macOS volume) — otherwise the stock files' `security.selinux` contexts and
ownership are silently dropped and the Echo hangs at boot. Verified the repacked image keeps them:
`/system/hassmic/*` labeled `system_file:s0`, and all 2751 stock files retained their own
owners/contexts (`mixer_exec`, `BTSinkPlayer_exec`, …). `adb` reaches the device from the container
through the Mac's adb server; the final flash stays on macOS (no USB passthrough in Docker-on-Mac).

Flash (to the inactive slot, which the installer also Root-ADB-patches, then activates) is the only
step left. Will report back once it boots and adopts in Home Assistant.
