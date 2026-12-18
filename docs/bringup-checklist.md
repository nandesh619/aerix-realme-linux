# Bring-up gates (do not skip)

## Gate 0 — source audit
- [ ] Pin kernel repository commit SHA.
- [ ] Verify RMP6768_defconfig exists at that commit.
- [ ] Compare config with build.config.RMP6768.
- [ ] Inspect DTBs and compare against live Android device tree.
- [ ] Identify microSD host controller and confirm driver built-in status.
- [ ] Identify USB gadget dependencies and RNDIS support.
- [ ] Audit reserved-memory nodes and bootloader memory map.
- [ ] Identify Android/vendor services required by Wi-Fi and storage.

## Gate 1 — CI build
- [ ] Kernel compiles with recorded compiler versions.
- [ ] DTB outputs are enumerated and hashed.
- [ ] Alpine ARM64 rootfs archive builds and passes inspection.
- [ ] Save full logs and source commit IDs.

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
