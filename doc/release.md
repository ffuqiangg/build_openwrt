### 📝 基础信息

- 默认IP: 192.168.1.99 ，密码: password
- sing-box 脚本文档 : ⌈ [sing-box OpenWrt 安装与配置指南](https://github.com/ffuqiangg/openwrt-script/blob/main/sing-box/readme.md) ⌋ 、mihomo 脚本文档 : ⌈ [Mihomo 核心轻量化启动器说明文档](https://github.com/ffuqiangg/openwrt-script/blob/main/mihomo/readme.md) ⌋
- 各个科学插件如果不知道该如何选择可参考 **Readme 文档** 的 [科学上网插件对比](https://github.com/ffuqiangg/build_openwrt/blob/main/doc/readme.md#4-%EF%B8%8F-科学上网插件对比) 部分。

##

### ✨ 更新内容

- 更新 sing-box 到 1.14.x 版本，取消编译 luci-app-homeproxy 。
- iStoreOS 固件切换到 istoreos-25.12 分支。
- LEDE，iStoreOS 固件不再编译提供 packages 包（感觉没什么大用）。
- 所有固件均切换到 apk 包管理器，弃用 opkg 包管理器。
- 撤销部分作用不大的优化措施。
- 迁移 sing-box / mihomo 脚本到新仓库 [openwrt-script](https://github.com/ffuqiangg/openwrt-script) 。
