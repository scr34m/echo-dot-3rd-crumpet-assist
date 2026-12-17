# hassmic on an Echo Dot 3 refresh (crumpet / C78MP8), from macOS + Docker

Turning an **Echo Dot 3rd gen refresh** (model **C78MP8**, codename **`crumpet`**, MediaTek
MT8167) into a local **Home Assistant voice satellite** with **hassmic** (the
[echo-dot-assist](https://github.com/Gamer92000/echo-dot-assist) project), when your PC is a
**Mac (Apple Silicon)**.

> **Status.** Unlock + root, the hassmic **build**, and the system-image **repack** are all done and
> verified on the device this was written for. The **flash** is the one step not yet executed (see
> §6, including an open A/B-slot question to resolve first). crumpet support on the echo-dot-assist
> side is an open PR (#380), not merged, so expect rough edges.

> **Risk.** The flash writes the system partition and can brick the Echo. Do it only with a full
> NAND backup and a BROM/RAM-recovery escape already in hand. No warranty.

---

## The device

- Echo Dot 3rd gen **refresh** (2019–2020), board **C78MP8**, SoC MediaTek MT8167.
- `ro.product.device` = `crumpet`, Fire OS **`NS65751`** (build `8888N`, FireOS 6.0).
- Active boot slot **`_a`**; `/` is read-only **squashfs** on UBI, mounted from `/dev/ubiblock1_0`.
- Not to be confused with the 2018 Dot 3 (`donut`, D9N29T) or the clock model (`doebrite`, 36EBT3).

## Two separate projects

1. **Unlock + root** — [Devily0204/echo-mt8167-installer](https://github.com/Devily0204/echo-mt8167-installer).
   A USB RAM-recovery exploit, a bootchain patch, and a Root-ADB install. Gives a permissive `su`
   domain over adb with **SELinux still Enforcing**. (R0rt1z2's unlock research under the hood.)
2. **hassmic** — [echo-dot-assist](https://github.com/Gamer92000/echo-dot-assist), crumpet support
   in open **PR #380** (`crumpet-support`). Keeps Amazon's mic front end (`mixer` + `libasp`) and
   wake-word engine (`libpryon.so`), replaces the Alexa app (`PuffinApp`) with the `hassmic` C daemon
   speaking ESPHome (default) or Wyoming.

The local LLM is **not** on the Echo: the Echo is an ESPHome voice satellite; Home Assistant runs the
Assist pipeline (e.g. Whisper STT + Ollama as the conversation agent + Piper TTS).

## 1. Unlock + root (done elsewhere)

Follow echo-mt8167-installer by hand. End state to verify over adb:

```sh
adb shell id            # uid=0(root) ... context=u:r:su:s0
adb shell getenforce    # Enforcing
adb shell getprop ro.product.device   # crumpet
```

On the device this guide was written for: fastboot via the USB test pads → RAM recovery →
`install-echo.sh --root-adb` (Mode 3): bootchain (`tee1` + `brhgptpl_0`, NS6548/3252 donor) +
**`boot_a`** Root-ADB patch, every write verified; **slot A patched in place, slot B left stock** as a
fallback; System and Userdata untouched.

**Back up the adb key pair** (`~/.android/adbkey`, `adbkey.pub`): Root-ADB trusts only that key, and
the Echo has no screen to re-pair. Lose it and you lose access short of re-flashing.

## 2. Firmware compatibility (NS65751 vs NS65741)

PR #380's `devices/crumpet` was measured on Fire OS **`NS65741`** and its `probe.sh` checks for
exactly that. A device on **`NS65751`** (8888N) still works — reported by `theanch92` on #135, and
confirmed here two ways.

**Hashes** of the probe libraries vs the port's `probe.md5`:

| file (`/system/...`) | result | matters because |
|---|---|---|
| `lib/libmixerAPI.so` | **match** | hassmic's audio-mixer client ABI |
| `lib/libasp.so` | **match** | audio front end |
| `bin/mixer` | **match** | mixer daemon |
| `lib/libpryon.so` | differ (NS65751's) | wake word — bytes differ, **symbols present** |
| `bin/PuffinApp` | differ | Amazon's Alexa app — **irrelevant**, hassmic replaces it |

**ABI symbol check** (the real test, since the Makefile links with
`--unresolved-symbols=ignore-in-shared-libs`, so a clean link proves nothing by itself):

```sh
# every Pryon symbol hassmic/pryon_test reference, vs what the device's libpryon exports
nm -D -u build/crumpet/hassmic build/crumpet/pryon_test | awk '{print $NF}' | grep -i pryon | sort -u > need.txt
nm -D --defined-only firmware/crumpet/rootfs/system/lib/libpryon.so | awk '{print $NF}' | grep -i pryon | sort -u > have.txt
comm -23 need.txt have.txt     # -> empty: 0 of 12 referenced symbols missing
```

Result: **0 missing** (12 referenced, 3529 exported). The audio path's three files are byte-identical
and `libpryon` is ABI-compatible. Consequence: the port's **firmware gate rejects NS65751 as-is**, so
this is the manual path — effectively extending the port to NS65751 (worth a PR into `device.conf` /
`probe.md5`). The gate workaround is in §5 step 4.

## 3. Why Docker — the macOS gotchas

`scripts/install-system-ubi.sh` repacks the read-only squashfs system: dump the running volume →
`unsquashfs -xattrs` → add `/system/hassmic/*` and `hassmic.rc` (via an `mksquashfs` pseudo-file list
that also sets each new file's `security.selinux` label) → `mksquashfs`. **The stock files' SELinux
contexts and ownership must survive this**, or the Echo hangs at boot with no USB.

- macOS has no `security.*` xattr namespace, so a repack there silently drops the contexts. A
  **privileged Linux container preserves them**.
- **The extraction tree must also live on a Linux filesystem**, not on the bind-mounted Mac volume —
  `unsquashfs -xattrs` onto the Mac mount fails with *"extended attributes are not supported by the
  destination filesystem"*. Fix: put `build/` on a container volume (`-v /work/build`), §5 step 5.
- Docker-on-Mac (OrbStack included) has **no USB passthrough**. Two consequences:
  - the **final flash** (`install_transaction.py`, over USB) runs **on macOS**;
  - inside the container, `adb` reaches the USB device through the Mac's adb server with
    `ADB_SERVER_SOCKET=tcp:host.docker.internal:5037` (the big system dump is still done natively on
    the Mac, to avoid streaming 130 MB over that bridge).

## 4. The build/repack container

`docker/Dockerfile` — **Ubuntu 24.04**, `linux/amd64` (NDK r21e ships a linux-x86_64 clang only; runs
under OrbStack's amd64 emulation on Apple Silicon), with `squashfs-tools`, `attr`, `adb`, build tools,
and the official **NDK r21e** at `/opt/android-ndk-r21e` (URL + sha256 `ad7ce54…` as echo-dot-assist's
own CI uses). Two deliberate choices, both learned the hard way:

- **24.04, not 22.04.** `install-system-ubi.sh` writes its pseudo-file list in the lower-case
  `d`/`f`/`x` form. squashfs-tools **4.5** (22.04) *rejects* that format; **4.6.1** (24.04) accepts it
  and, run privileged, round-trips ownership + `security.selinux` intact.
- **`unsquashfs -version` wrapper.** The script's pre-flight runs `unsquashfs -version`, which exits
  **1** on squashfs-tools ≥ 4.5 (prints the version, then reports no filesystem arg) and trips the
  "must run as root" guard even though the tool works. The Dockerfile shims that one bare invocation
  to exit 0 and passes every other call straight through, so the project script runs **unmodified**.

```sh
docker build --platform linux/amd64 -t echo-hassmic-build docker/
# the Makefile + build.sh look for toolchain/android-ndk-r21e (git-ignored); point it at the baked-in NDK:
ln -sfn /opt/android-ndk-r21e echo-dot-assist/toolchain/android-ndk-r21e
```

`scripts/lib/build.sh` falls back to `PREBUILT` unless `toolchain/android-ndk-r21e` exists, so the
symlink is what makes `install-system-ubi.sh`'s `build_binaries` build from source. (For a plain
`make` the baked-in `ENV NDK=/opt/android-ndk-r21e` is already enough.)

## 5. Build → repack (verified; run from the `echo-dot-assist` checkout)

```sh
cd echo-dot-assist     # on the Mac; $PWD below is this dir
```

1. **Stock libs to link against** — pull them straight off the rooted device (simpler than unpacking
   the whole image; the build needs the four `LIBS` from `device.mk`, the rest are for the probe):
   ```sh
   mkdir -p firmware/crumpet/rootfs/system/lib firmware/crumpet/rootfs/system/bin
   for f in libmixerAPI libpryon libopus libz libasp; do adb pull /system/lib/$f.so firmware/crumpet/rootfs/system/lib/; done
   for b in mixer PuffinApp; do adb pull /system/bin/$b firmware/crumpet/rootfs/system/bin/; done
   ```
2. **magiskpolicy32** — from Magisk v30.7 (APK sha256 `e0d32d21…e9ebd5`):
   ```sh
   curl -fsSL -o /tmp/Magisk-v30.7.apk https://github.com/topjohnwu/Magisk/releases/download/v30.7/Magisk-v30.7.apk
   unzip -p /tmp/Magisk-v30.7.apk lib/armeabi-v7a/libmagiskpolicy.so > firmware/crumpet/magiskpolicy32
   chmod 755 firmware/crumpet/magiskpolicy32
   ```
3. **Build** the ARM binaries against the device's own libs, in the container:
   ```sh
   docker run --rm --platform linux/amd64 -v "$PWD":/work -w /work echo-hassmic-build \
     bash -lc 'git config --global --add safe.directory /work && make DEVICE=crumpet'
   ```
   (`build/crumpet/hassmic` + `runas plugrun otatool mixcap mixplay latency pryon_test aed_test
   whisper_test`.) Then run the ABI check from §2.
4. **Dump the running system** — natively on the Mac over USB. **Use the active slot's node**, which on
   this device is `ubiblock1_0` (slot `_a`), *not* the `ubiblock1_1` baked into `device.conf` (that was
   the port author's slot `_b`); read it from `/proc/mounts`:
   ```sh
   adb shell 'grep " / " /proc/mounts'          # -> /dev/ubiblock1_0 / squashfs ...
   adb shell 'cat /dev/block/ubiblock1_0' > firmware/crumpet/system-stock.img   # 136626176 bytes, magic "hsqs"
   ```
   **Firmware gate.** For `INSTALL=twrp-ubi` there is **no** `HASSMIC_FIRMWARE_OK` bypass (that only
   exists for `INSTALL=running`), and the probe differs (libpryon/PuffinApp), so
   `device_check_firmware` would hard-stop. Declare NS65751 support — correct for this device — so the
   gate passes at the display-id check:
   ```sh
   sed -i '' 's/^FIRMWARE_ID=NS65741/FIRMWARE_ID=NS65751/' devices/crumpet/device.conf
   ```
5. **Repack** — privileged, `build/` on a container volume (xattr-capable fs), adb bridged to the Mac
   server; the dump above is reused (no `SYSTEM_UBI_DEV` edit needed). Copy the image back out to the
   bind mount at the end:
   ```sh
   docker run --rm --privileged --platform linux/amd64 \
     -e ADB_SERVER_SOCKET=tcp:host.docker.internal:5037 \
     -v "$PWD":/work -v /work/build -w /work echo-hassmic-build \
     bash -lc 'git config --global --add safe.directory /work \
       && sh scripts/install-system-ubi.sh \
       && cp build/crumpet/ubi-system-hassmic.img /work/firmware/crumpet/system-hassmic.img'
   ```
   Produces `firmware/crumpet/system-hassmic.img` (≈111 MB; the repacked squashfs is tighter than the
   padded 136 MB volume dump). The script also creates **`secrets/update.key`** (root-owned, since the
   container ran as root) and pushes a stub `hassmic.conf` + clears `/data/local/hassmic/ota` on the
   device — harmless, reversible, no flash yet. **Back up `secrets/update.key`.**
6. **Verify** the repacked image before trusting it — unpack in the container and check the injected
   files' labels *and* that stock files kept their own ownership/context:
   ```sh
   docker run --rm --privileged --platform linux/amd64 -v "$PWD":/work -v /work/build -w /work \
     echo-hassmic-build bash -c 'unsquashfs -xattrs -d /tmp/v firmware/crumpet/system-hassmic.img >/dev/null;
       ls /tmp/v/system/hassmic | head;
       getfattr -n security.selinux --only-values /tmp/v/system/hassmic/hassmic;   # u:object_r:system_file:s0
       stat -c %u:%g /tmp/v/system/bin/mixer;                                       # 1005:1005 (NOT flattened)
       getfattr -n security.selinux --only-values /tmp/v/system/bin/mixer'          # u:object_r:mixer_exec:s0
   ```
   On this device: `/system/hassmic/*` → `0:2000` + `system_file:s0`, `hassmic.rc` → `0:0` +
   `system_file:s0`, and all 2751 stock files kept their real owners and contexts
   (`mixer_exec`, `BTSinkPlayer_exec`, …). **This is the check that the boot-hang bug was avoided.**

## 6. Flash — on macOS, from RAM recovery (NOT YET DONE)

**Which slot — resolved** (from `echo-mt8167-installer/tools/install_transaction.py` + `install_slot.py`):

- We boot **slot A** (`ubiblock1_0`, rooted `boot_a` + stock `system_a`). The installer picks
  `target = the inactive slot` → **slot B**, after checking the live slot equals `--expect-active-slot`.
- In one transaction it: re-applies the **bootchain patch** (`install_bootchain`, donor), **Root-ADB-patches
  `boot_B`** with our `adbkey.pub` (`patch_fireos_root_adb.py`), writes our **hassmic image to `system_B`**,
  then **activates slot B** (`bcb-activate`). Any failure → **automatic rollback** to the pre-write
  snapshot, RAM recovery stays up.
- So **root is preserved**: the installer roots the target slot's boot itself — booting the inactive slot
  does *not* lose root. **Slot A stays rooted + stock** as the rollback/fallback. The concern about losing
  root by switching slots does not apply here.

Prerequisites (note: these differ from the bare command the echo-dot-assist repack prints):

- Run it **from the RAM recovery** that rooted the Echo (re-enter the exploit); `install_slot` refuses
  outside recovery (`getprop ro.echo.recovery`). Not from the normal rooted OS.
- `--images` needs **both** `system.img` (= our `firmware/crumpet/system-hassmic.img`, renamed) **and**
  `boot.img` = the **stock** crumpet boot (unpatched). A clean copy is in the pre-root backup:
  `installer/backup-01/mtd15-boot_b.bin` (slot B was left stock). *Not* `mtd13-boot_a.bin` if that was
  dumped after patching — here backup-01 predates the root, so either is stock, but use the one verified
  against the firmware.
- `--adb-public-key ~/.android/adbkey.pub` — the only key Root-ADB will trust (screenless device).
- `--donor-dir <NS6548/3252 donor cache>` (the one from the root step), `--expect-active-slot a`,
  `--work <new empty dir>` (rollback snapshot; needs free disk).

**Recommended:** drive it through `tools/install_echo.py` **Mode 1 (`--images`)** — the same top-level tool
used for rooting — which wires `patch_fireos_root_adb.py` + `install_bootchain` + `install_transaction`
together and handles slot activation, rather than calling `install_transaction.py` raw (which does **not**
itself Root-ADB-patch the boot, and whose required `--expect-active-slot` the repack's printed command
omits).

**First boot can take several minutes** — not a brick. Logs: `/data/local/hassmic/boot.log`.

## 7. Adopt in Home Assistant

1. Join Wi-Fi (`scripts/wifi-join.sh` after `scripts/deploy.sh` + `lockdown.sh`).
2. HA shows a discovered **ESPHome** device (port 26053, empty encryption key — HA sets one).
3. Pick the Assist pipeline, say "Alexa".
4. Back up `secrets/update.key` (signs future OTA updates).

## References

- echo-dot-assist PR #380 — https://github.com/Gamer92000/echo-dot-assist/pull/380
- echo-dot-assist issue #135 (crumpet tracking, theanch92's NS65751 write-up)
- Devily0204/echo-mt8167-installer — unlock + root + RAM-recovery flashing (`install_transaction.py`)
- `devices/crumpet/README.md` and `device.conf` in PR #380
