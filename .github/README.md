# OpenWrt for Tenda AN7563 routers (ME6 Pro, TE6L Pro / BE6L Pro)

OpenWrt for Tenda's BE5100 Wi-Fi 7 routers on the Airoha AN7563 platform,
with NPU Wi-Fi offload. The stock Tenda bootloader is kept; install is over
UART.

Branch `tenda-an7563` is:

1. OpenWrt `main` at `ebd0337363` (2026-11-20)
2. **pabragin's Xiaomi BE5000 patch series** (158 patches, release
   `be5000-openwrt-20261201`): the AN7563 kernel support, NPU and Wi-Fi
   offload this build depends on
3. three Tenda commits:
   - `airoha: support chosen/bootargs-override`
   - `airoha: an7563: add support for Tenda TE6L Pro`
   - `airoha: an7563: add support for Tenda ME6 Pro`

## Credits

This port is a thin layer on top of other people's work.

- **pabragin** — [xiaomi-be5000-openwrt](https://github.com/pabragin/xiaomi-be5000-openwrt):
  OpenWrt for the Xiaomi BE5000, the same AN7563 + MT7992 platform. The
  AN7563 kernel support, the AN7552 NPU firmware and mt76 NPU offload, the
  Ethernet/PPE/EN8811H fixes, the thermal and cpufreq support and the LuCI
  apps (NPU, MLO, temperatures) all come from that series. Without it this
  port would not exist.
- **X-WRT / ptpt52** — [x-wrt/x-wrt](https://github.com/x-wrt/x-wrt): the
  first AN7563 support for Tenda (commit `be825f1`, Tenda BE6L Pro). The
  board data (GPIOs, flash layout, MAC and calibration offsets), the
  `God1` image header for the stock bootloader and the ARM
  `bootargs-override` kernel patch (`926-arm-add-cmdline-override.patch`)
  come from X-WRT.
- **wormsnakelab** — [tenda-be6l-pro-openwrt](https://github.com/wormsnakelab/tenda-be6l-pro-openwrt):
  the stock BE6L Pro boot log, device tree and U-Boot environment, which
  confirmed the second PCIe link and the bootloader's TFTP procedure.
- The OpenWrt project and the upstream Linux Airoha developers.

## Supported devices

| Device | Status |
|---|---|
| **Tenda ME6 Pro** (FCC: MESH6EP) | **Tested**: initramfs boot, sysupgrade, boot from flash, both PCIe links, NPU offload, Factory calibration, AP on 2.4 GHz and 5 GHz 160 MHz (DFS), LAN and 2.5G WAN, MACs, cpufreq, thermal |
| **Tenda TE6L Pro / BE6L Pro** | Builds; same image layout and boot path as the ME6 Pro, **not yet run on hardware** |

### Hardware

| | ME6 Pro | TE6L Pro / BE6L Pro |
|---|---|---|
| SoC | Airoha AN7563PT, 2× Cortex-A53 1 GHz (AArch32) | same |
| RAM | 512 MiB DDR3 | same |
| Flash | 128 MiB SPI-NAND (ESMT F50L1G41LB) | same, or Winbond W25N01G |
| Wi-Fi | MT7992 (MT7991AV + MT7976DAN, 5 external FEMs), 2.4 GHz 2×2 + 5 GHz 3×3, both PCIe links | MT7992 (MT7991AV + MT7976CN) |
| 2.5G port | Airoha EN8811H → `eth1` (WAN) | same |
| 1G ports | 2 (`lan1`, `lan2` = switch ports 3, 4) | 3 (`lan2`–`lan4` = switch ports 2–4) |
| Buttons | Mesh (GPIO 0), Reset (GPIO 5) | Mesh/Reset (GPIO 5) |
| LEDs | green (GPIO 8), red (GPIO 9) | same |

## Building

```sh
git clone -b tenda-an7563 https://github.com/LS3434/openwrt-an7563.git
cd openwrt-an7563
./scripts/feeds update -a && ./scripts/feeds install -a

cat > .config <<'EOF'
CONFIG_TARGET_airoha=y
CONFIG_TARGET_airoha_an7563=y
CONFIG_TARGET_airoha_an7563_DEVICE_tenda_me6-pro=y
CONFIG_TARGET_ROOTFS_INITRAMFS=y
CONFIG_PACKAGE_luci=y
CONFIG_PACKAGE_luci-app-be5000-temp=y
# CONFIG_KERNEL_WERROR is not set
EOF
make defconfig
make -j$(nproc) download
make -j$(nproc)
```

For the TE6L Pro use `CONFIG_TARGET_airoha_an7563_DEVICE_tenda_te6l-pro=y`.

The images are in `bin/targets/airoha/an7563/`:

- `openwrt-airoha-an7563-tenda_<board>-initramfs-kernel.bin`: boot it from U-Boot first
- `openwrt-airoha-an7563-tenda_<board>-squashfs-sysupgrade.bin`: install it from the initramfs

Notes:

- **Kernel Rust:** with `CONFIG_EXPERIMENTAL=y`, current OpenWrt picks a
  Rust toolchain and turns on `CONFIG_KERNEL_RUST`. On 32-bit ARM the
  Rust objects use a different `wchar_t` size, and with
  `CONFIG_KERNEL_WERROR=y` linking `vmlinux` fails. Leave `EXPERIMENTAL`
  off, or set `CONFIG_DEVEL=y`, `CONFIG_RUST_TOOLCHAINOPTS=y` and
  `# CONFIG_KERNEL_RUST is not set`.
- pabragin's series adds several pinned VPN feeds (AmneziaWG, zapret,
  podkop, Passwall, OpenClash and others) to `feeds.conf.default`. They
  are not needed for this port; comment them out if you don't use them.
- Don't use pabragin's `diffconfig`; it selects the Xiaomi BE5000 and
  `CONFIG_ALL_KMODS=y`.

## Installation

You need a 3.3 V USB-UART adapter (115200 8n1). On the ME6 Pro the UART
header is next to the flash chip, under the heat sink.

Installing overwrites **both stock firmware banks and the stock config
area**. Back up the flash first (step 3).

**1. Stop U-Boot.** Power on and press **Ctrl+C** at
`Hit ctrl+c to stop autoboot`. If Tenda's HTTP recovery starts, press
Ctrl+C again until you get the `ECNT>` prompt.

**2. Load and boot the initramfs** (it runs from RAM; nothing is written).

Over TFTP: give the PC the static address `192.168.1.66/24`, serve the
initramfs with a TFTP server, then:

```text
setenv serverip 192.168.1.66
setenv tftpblocksize 1024
tftpboot 0x88000000 openwrt-airoha-an7563-tenda_me6-pro-initramfs-kernel.bin
bootm 0x88000000
```

The stock U-Boot's Ethernet can be unreliable (`T` timeouts that keep
restarting). If so, try another port or a small switch in between, or
load it over the serial line instead (about 20 minutes at 115200 baud):

```text
loady 0x88000000
```

then send the file with YMODEM (for example `picocom -b 115200 --send-cmd "sb -vv" /dev/ttyUSB0`,
Ctrl+A Ctrl+S), and run `bootm 0x88000000`.

**3. Back up the flash.** OpenWrt is on `192.168.1.1`; on the PC:

```sh
for i in 0 1 2 3 4 5 6 7; do
  n=$(ssh root@192.168.1.1 "grep ^mtd$i: /proc/mtd | cut -d'\"' -f2")
  ssh root@192.168.1.1 "cat /dev/mtd$i" > "mtd$i-$n.bin"
done
sha256sum *.bin > SHA256SUMS
```

Keep these files. `Factory` holds your unit's Wi-Fi calibration and
cannot be recreated.

**4. Install:**

```sh
scp -O openwrt-airoha-an7563-tenda_me6-pro-squashfs-sysupgrade.bin root@192.168.1.1:/tmp/
ssh root@192.168.1.1 sysupgrade -n /tmp/openwrt-airoha-an7563-tenda_me6-pro-squashfs-sysupgrade.bin
```

On the next boot U-Boot prints `Cann't find image at 0x2cc0000` (stock
bank 2 is gone, as intended), boots image 1 and starts OpenWrt from flash.

Wi-Fi is disabled after installation. Attach the antennas first, then
enable the radios in LuCI and set your country.

## Flash layout

| Offset | Partition | Contents |
|---|---|---|
| `0x0000000` | Bootloader, u-boot-env | stock, read-only |
| `0x0100000` | Factory | Wi-Fi calibration, radio MAC at `0x4` (read-only) |
| `0x0500000` | kernel | 16-byte `God1` header + FIT (6 MiB) |
| `0x0b00000` | ubi | `rootfs` (squashfs) + `rootfs_data` (overlay); was stock KernelFS1/2 and CFM |
| `0x6480000` | CFG, MISC2, art | stock, read-only (LAN MAC from `CFG` `HW_NIC0_ADDR`) |

About 64 MiB is free for packages on `/overlay`.

## Recovery

- Get back into OpenWrt at any time with steps 1–2 (TFTP or `loady`).
- Back to stock: write your backups back from the initramfs, or use
  Tenda's HTTP recovery in U-Boot (the first Ctrl+C starts it on
  `192.168.1.1`) with a Tenda firmware file.

## Known issues and notes

- `WDT failed to set timeout 30s: Invalid argument` at boot: the AN7563
  watchdog's maximum is about 28 s. procd keeps feeding it with the
  driver's timeout; this is harmless and also happens on the BE5000.
- In the initramfs, `ubi0: … failed to attach mtd4` is expected before
  installation: the area still holds Tenda's UBI and is left untouched
  until sysupgrade formats it.
- 5 GHz at 160 MHz on channels 36–64 waits 60 s for radar detection (DFS)
  after each start. The `Can't set DFS state for freq 5180–5240 MHz`
  warnings are harmless.
- ME6 Pro: which physical jack is `lan1` and which `lan2` is not yet
  confirmed against the case labels.
- Not tested yet: Wi-Fi 7 (EHT) clients and MLO, the TE6L Pro / BE6L Pro
  on hardware.

## License

OpenWrt and these patches are GPL-2.0 (see `COPYING`). For the AN7552 NPU
firmware and the other parts of pabragin's series, see
[xiaomi-be5000-openwrt](https://github.com/pabragin/xiaomi-be5000-openwrt).
