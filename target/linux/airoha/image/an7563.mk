define Target/Description
	Build firmware images for Airoha AN7563 (ARMv8 Cortex-A53 running
	in AArch32 mode) based boards.
endef

define Build/an7563-uboot
  cat $(STAGING_DIR_IMAGE)/an7563_$1-u-boot.bin >> $@
endef

define Device/airoha_an7563-evb
  DEVICE_VENDOR := Airoha
  DEVICE_MODEL := AN7563 Evaluation Board
  DEVICE_DTS := an7563-evb
  KERNEL_LOADADDR := 0x80088000
  ARTIFACT/u-boot.bin := an7563-uboot rfb
  ARTIFACTS := u-boot.bin
endef
TARGET_DEVICES += airoha_an7563-evb

# Stock Tenda bootloader: 16-byte "God1" header before the FIT: magic, a
# zero word, then the CRC32 and length of the payload (as in a gzip
# trailer). The stock image1 header on an ME6 Pro has zero there too; the
# "flags" U-Boot prints when it picks a bank are kept elsewhere.
define Build/tenda-mkdualimageheader
	printf '%b' "\x47\x6f\x64\x31\x00\x00\x00\x00" > "$@.new"
	$(STAGING_DIR_HOST)/bin/libdeflate-gzip -c "$@" | tail -c8 >> "$@.new"
	cat "$@" >> "$@.new"
	mv "$@.new" "$@"
endef

# Stock Tenda bootloader and flash layout, shared by the AN7563 boards
define Device/tenda_an7563
  DEVICE_VENDOR := Tenda
  DEVICE_PACKAGES := an7552-npu-firmware kmod-phy-airoha-en8811h \
	kmod-mt7996e kmod-mt7992-23-firmware wpad-mbedtls iw nand-utils \
	luci-app-an7552-npu
  KERNEL_LOADADDR := 0x80088000
  # As X-WRT: the initramfs goes into the FIT as a separate ramdisk, so
  # the stock U-Boot does not have to unpack one large kernel image.
  # Recursive (=): boards set DEVICE_DTS after including this base.
  KERNEL_INITRAMFS = kernel-bin | lzma | \
	fit lzma $$(KDIR)/image-$$(firstword $$(DEVICE_DTS)).dtb with-initrd | \
	pad-to 64k
  KERNEL_SIZE := 6144k
  BLOCKSIZE := 128k
  PAGESIZE := 2048
  UBINIZE_OPTS := -E 5
  IMAGE/sysupgrade.bin := append-kernel | tenda-mkdualimageheader | \
	check-size $$$$(KERNEL_SIZE) | sysupgrade-tar kernel=$$$$@ | \
	append-metadata
endef

define Device/tenda_me6-pro
  $(Device/tenda_an7563)
  DEVICE_MODEL := ME6 Pro
  DEVICE_DTS := an7563-tenda-me6-pro
endef
TARGET_DEVICES += tenda_me6-pro

define Device/tenda_te6l-pro
  $(Device/tenda_an7563)
  DEVICE_MODEL := TE6L Pro
  DEVICE_ALT0_VENDOR := Tenda
  DEVICE_ALT0_MODEL := BE6L Pro
  DEVICE_DTS := an7563-tenda-te6l-pro
endef
TARGET_DEVICES += tenda_te6l-pro

# LuCI languages besides English, which is built in
XIAOMI_BE5000_LUCI_LANGS := ru uk zh-cn de es fr pt-br

define Device/xiaomi_be5000
  DEVICE_VENDOR := Xiaomi
  DEVICE_MODEL := BE5000
  DEVICE_DTS := an7563-xiaomi-be5000
  DEVICE_PACKAGES := an7552-npu-firmware kmod-phy-airoha-en8811h \
	kmod-mt7996e kmod-mt7992-23-firmware wpad-mbedtls iw nand-utils \
	luci-app-an7552-npu luci-app-be5000-temp \
	$(foreach lang,$(XIAOMI_BE5000_LUCI_LANGS),luci-i18n-base-$(lang) \
		luci-i18n-firewall-$(lang) luci-i18n-package-manager-$(lang) \
		luci-i18n-an7552-npu-$(lang) luci-i18n-be5000-temp-$(lang))
  KERNEL_LOADADDR := 0x80088000
  IMAGE_SIZE := 24576k
  IMAGE/sysupgrade.bin := append-kernel | pad-to 128k | append-rootfs | \
	pad-rootfs | append-metadata | check-size
  ARTIFACT/u-boot.bin := an7563-uboot xiaomi_be5000
  ARTIFACTS := u-boot.bin
endef
TARGET_DEVICES += xiaomi_be5000

define Device/xiaomi_be5000-full
  $(Device/xiaomi_be5000)
  DEVICE_VARIANT := (VPN)
  DEVICE_PACKAGES += -dnsmasq dnsmasq-full \
	kmod-amneziawg amneziawg-tools luci-proto-amneziawg \
	luci-i18n-amneziawg-ru zapret luci-app-zapret \
	https-dns-proxy luci-app-https-dns-proxy pbr luci-app-pbr amnezia-xray-core \
	luci-app-xray kmod-nft-tproxy luci-app-amneziawg-menu luci-theme-argon \
	$(foreach lang,$(XIAOMI_BE5000_LUCI_LANGS),luci-i18n-https-dns-proxy-$(lang) \
		luci-i18n-pbr-$(lang) luci-i18n-amneziawg-menu-$(lang) \
		luci-i18n-argon-config-$(lang))
  SUPPORTED_DEVICES := xiaomi,be5000
  ARTIFACTS :=
endef
TARGET_DEVICES += xiaomi_be5000-full
