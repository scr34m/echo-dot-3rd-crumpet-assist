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
