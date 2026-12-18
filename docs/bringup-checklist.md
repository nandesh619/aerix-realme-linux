# Bring-up gates (do not skip)

## Gate 0 — source audit
- [ ] Pin kernel repository commit SHA.
- [x] Verify RMP6768_defconfig exists at the recorded source commit.
- [x] Confirm the kernel Makefile builds MT6768 base DTB and Oppo DTBO overlays.
- [x] Keep base DTBs and DTBO overlays in separate CI artifact directories.
- [ ] Identify the exact overlay for the Realme Pad using live Android DT and
      device/vendor evidence; do not infer it from the chipset codename.
- [ ] Compare the decompiled base+candidate overlay against the live Android
      device tree, including every reserved-memory region.
- [ ] Identify microSD host controller and confirm driver built-in status.
- [ ] Identify USB gadget dependencies and RNDIS support.
- [ ] Audit bootloader memory handoff and reserved-memory map.
- [ ] Identify Android/vendor services required by Wi-Fi and storage.

## Gate 1 — CI build
- [x] Kernel compiles with recorded source commit.
- [x] Kernel and DTB artifact checksums verified for the successful build.
- [ ] Re-run CI after DTBO artifact separation change; verify DTBO outputs and hashes.
- [x] Alpine ARM64 rootfs archive builds.
- [ ] Record compiler versions and preserve full logs.

## Gate 2 — boot design (still no flashing)
- [ ] Confirm LK boot image format and header requirements.
- [ ] Confirm temporary boot support for a custom image.
- [ ] Establish a tested recovery route to original Android.
- [ ] Build device-specific initramfs mounting microSD by PARTUUID.
- [ ] Configure USB RNDIS before switching root.
- [ ] Never guess DTB, boot offsets, reserved memory or partition names.

## Gate 3 — controlled device test
- [ ] Read-only hardware audit captured.
- [ ] Verify artifact checksums.
- [ ] Test only with reversible method and recovery plan.
- [ ] First success: Alpine shell reachable over USB SSH.
- [ ] Confirm Android still boots normally.

## Gate 4 — server
- [ ] Persistent storage and clean reboot behavior.
- [ ] USB networking reliability.
- [ ] Wi-Fi firmware/userspace initialization.
- [ ] Install services incrementally; no Docker initially.
- [ ] Test thermals, RAM pressure, storage wear and long-term stability.
