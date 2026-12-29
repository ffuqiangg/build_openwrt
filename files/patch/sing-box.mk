include $(TOPDIR)/rules.mk

PKG_NAME:=sing-box
PKG_VERSION:=1.14.12
PKG_RELEASE:=1

PKG_LICENSE:=GPL-3.0-or-later
PKG_LICENSE_FILES:=LICENSE

# 仅支持 x86_64 和 aarch64 对应的 musl 预编译包
SB_ARCH:=
ifeq ($(ARCH),x86_64)
  SB_ARCH:=amd64-musl
else ifeq ($(ARCH),aarch64)
  SB_ARCH:=arm64-musl
endif

ifeq ($(SB_ARCH),)
  $(error Unsupported ARCH '$(ARCH)' for $(PKG_NAME) prebuilt binary; only x86_64 and aarch64 are supported)
endif

# 请替换为对应压缩包的真实 SHA-256（构建前可用 sha256sum 生成）
HASH_amd64-musl:=sha256:af599c3122826740e6bf7fd17f5bda17727d997a7c84e915715ca2c3602568ba
HASH_arm64-musl:=sha256:2b082a0057182ef7aa8fce812739c5f82d9d4474365bf9a9b1747971705beec1

PKG_HASH:=$(HASH_$(SB_ARCH))
ifeq ($(strip $(PKG_HASH)),)
  $(error Missing PKG_HASH for $(SB_ARCH))
endif

PKG_SOURCE:=$(PKG_NAME)-$(PKG_VERSION)-linux-$(SB_ARCH).tar.gz
PKG_SOURCE_URL:=https://github.com/SagerNet/sing-box/releases/download/$(PKG_VERSION)/
PKG_MIRROR_HASH:=$(PKG_HASH)

PKG_BUILD_DIR:=$(BUILD_DIR)/$(PKG_NAME)-$(PKG_VERSION)-linux-$(SB_ARCH)

include $(INCLUDE_DIR)/package.mk

define Package/sing-box
  SECTION:=net
  CATEGORY:=Network
  TITLE:=The universal proxy platform (prebuilt musl binary)
  URL:=https://sing-box.sagernet.org/
  DEPENDS:=@(x86_64||aarch64) +ca-bundle +kmod-tun
endef

define Package/sing-box/description
  Prebuilt sing-box binary for x86_64 and aarch64 (musl).
endef

define Build/Compile
	# 使用预编译二进制，跳过编译
endef

define Package/sing-box/install
	$(INSTALL_DIR) $(1)/usr/bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/sing-box $(1)/usr/bin/sing-box
endef

$(eval $(call BuildPackage,sing-box))