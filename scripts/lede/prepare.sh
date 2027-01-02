# 注意：此脚本在容器内运行
#
# p: 打印日志
# clone: git浅克隆，参数1: 分支名 参数2: 仓库地址 参数3: 目标目录
# set_env: 设置环境变量，参数1: 变量名 参数2: 变量值
#
# 运行到这个脚本时依赖已安装；${workdir} 和 ${ffdir} 已设置
#

p "配置 git"
git config --global user.name "github-actions[bot]"
git config --global user.email "41898282+github-actions[bot]@users.noreply.github.com"
git config --global core.abbrev auto


p "修改时区为上海"
sudo ln -sf /usr/share/zoneinfo/Asia/Shanghai /etc/localtime

p "获取基础变量"
build_date=$(date +%Y.%m.%d)
. set_env "build_date" "${build_date}"


p "克隆 lede 到 ${workdir}/openwrt"
. set_env "wrtdir" "${workdir}/openwrt"
umask 0022
clone master ${lede_repo} ${wrtdir}
pushd ${wrtdir}
git config core.filemode false # 忽略权限变更
popd

version_number=$(date +%y.%-m.%-d)
. set_env "version_number" "R${version_number}"

p "下载其它仓库"
. set_env "otherdir" "${workdir}/other"
clone master ${immortalwrt_luci_repo} ${otherdir}/imm_luci_ma &
clone master ${immortalwrt_pkg_repo} ${otherdir}/imm_pkg_ma &
clone openwrt-25.12 ${openwrt_pkg_repo} ${otherdir}/openwrt_pkg_25 &
clone master ${v2ray_geodata_repo} ${otherdir}/v2ray_geodata &
clone master ${openwrt_add_repo} ${otherdir}/openwrt-add &
clone main ${podman_repo} ${otherdir}/podman &
clone main ${diskman_repo} ${otherdir}/diskman &
wait && sync

p "一些调整"
p "修改 IP ( 192.168.1.99 )"
sed -i "/lan) ipad=\${ipaddr:-/s/\${ipaddr:-\"[^\"]*\"}/\${ipaddr:-\"192.168.1.99\"}/" ${wrtdir}/package/base-files/*/bin/config_generate
p "编译优化"
sed -i 's/Os/O2/g' ${wrtdir}/include/target.mk
p "禁用 WIFI"
sed -i "s/disabled='0'/disabled='1'/g" ${wrtdir}/package/kernel/mac80211/files/lib/wifi/mac80211.sh
p "调整默认包"
sed -e 's/dnsmasq-full/dnsmasq/' -e 's/iptables //' -e 's/ip6tables libip6tc kmod-ipt-nat6 //' \
    -e 's/kmod-nf-nathelper kmod-nf-nathelper-extra kmod-ipt-raw //' \
    -e 's/iptables-mod-tproxy iptables-mod-extra ipset //' \
    -e 's/ddns-scripts_aliyun ddns-scripts_dnspod luci-app-ddns //' \
    -e 's/luci-app-autoreboot luci-theme-design luci-app-design-config //' \
    -e 's/luci-app-filetransfer luci-app-vsftpd luci-app-ssr-plus //' \
    -e 's/luci-app-accesscontrol luci-app-nlbwmon luci-app-turboacc luci-app-wol //' \
    -e 's/kmod-sched-core kmod-sched-bpf //' \
    -i ${wrtdir}/include/target.mk
p "修复温度显示"
sed -i '/CONFIG_SENSORS_ARM_SCPI/c\CONFIG_SENSORS_ARM_SCPI=y' ${wrtdir}/target/linux/amlogic/mesongx/config-6.18


p ">>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>"


p "进入编译目录 ${wrtdir}"
cd ${wrtdir}


p "处理 feeds"
./scripts/feeds update -a
./scripts/feeds install -a


p "应用自定义修改"
mkdir -p ./package/add
p "启用 bash"
sed -i 's,/bin/ash,/bin/bash,' ./package/base-files/files/{etc/passwd,usr/libexec/login.sh}


p "rpcd"
sed -i 's/option timeout 30/option timeout 60/g' ./package/system/rpcd/files/rpcd.config
sed -i 's#20) \* 1000#60) \* 1000#g' ./feeds/luci/modules/luci-base/htdocs/luci-static/resources/rpc.js

p "配置优化"
echo "
# 调优部分

# 确保缓冲区足够用，7.5MB的udp和6MB的tcp对于路由器足够大了
net.core.rmem_max = 7500000
net.core.wmem_max = 7500000
net.ipv4.tcp_rmem = 4096 131072 6291456
net.ipv4.tcp_wmem = 4096 16384 6291456

# 开启 TCP 连接复用 (主要用于出站连接，对作为客户端时有效)
net.ipv4.tcp_tw_reuse = 1

# 开启 TCP Fast Open
# 1: 仅作为客户端开启
# 2: 仅作为服务端开启
# 3: 两端都开启
# 应该设置为1, 3在国内会导致海外包被丢弃
net.ipv4.tcp_fastopen = 1

# 开启 MPTCP，默认不打开
# net.mptcp.mptcp_enabled = 1

# 关闭 MTU 探测，国内开启会有反效果
net.ipv4.tcp_mtu_probing = 0

# 默认是 1 (1/2 是数据, 1/2 是元数据)。
# 改为 -2 (3/4 是数据, 1/4 是元数据)。
# 在不增加 total 内存消耗的情况下，TCP 窗口变大 50%
net.ipv4.tcp_adv_win_scale = -2

# Cloudflare 设为 6MB (6291456)。
# tcp_rmem max 只有 6MB，这里设为 5MB 即可。
# 逻辑：当接收队列中的数据小于这个值时，如果不幸发生内存满，允许尝试整理(collapse)以挽救数据。
# 超过这个值，直接丢包，避免 CPU 飙升导致的高延迟。
net.ipv4.tcp_collapse_max_bytes = 5242880

# 系统级别最大打开文件数
fs.file-max = 65535

" >> ./package/base-files/files/etc/sysctl.d/10-default.conf
p "NETKIT"
sed -i '/NETKIT/c\CONFIG_NETKIT=y' ./target/linux/generic/config-6.18


p "调整刷机脚本"
rm -rf ./target/linux/amlogic/mesongx/base-files/root
mkdir -p ./target/linux/amlogic/mesongx/base-files/usr/sbin
cp -f ${ffdir}/scripts/lede/install-to-emmc.sh ./target/linux/amlogic/mesongx/base-files/usr/sbin/install-to-emmc.sh

p "调整 default-settings"
sed -i '/services/d' ./package/lean/default-settings/files/zzz-default-settings
sed -i 's/+luci-compat //' ./package/lean/default-settings/Makefile


# p "rust"
# rm -rf ./feeds/packages/lang/rust
# clone main ${rust_repo} ./feeds/packages/lang/rust
p "Coremark"
rm -rf ./feeds/packages/utils/coremark
cp -rf ${otherdir}/openwrt-add/legacy/openwrt_pkgs/coremark ./feeds/packages/utils/coremark

p "v2rayA"
rm -rf ./feeds/luci/applications/luci-app-v2raya ./feeds/packages/net/v2raya ./feeds/packages/net/xray-core
cp -rf ${otherdir}/imm_luci_ma/applications/luci-app-v2raya ./feeds/luci/applications/luci-app-v2raya
cp -rf ${otherdir}/imm_pkg_ma/net/v2raya ./feeds/packages/net/v2raya
cp -rf ${otherdir}/openwrt-add/legacy/openwrt_helloworld/xray-core ./feeds/packages/net/xray-core
p "OpenWrt-momo"
cp -rf ${otherdir}/openwrt-add/legacy/openwrt_helloworld/{luci-app-momo,momo} ./package/add/
rm -rf ./feeds/packages/net/sing-box/*
wget https://github.com/coolsnowwolf/packages/raw/refs/heads/master/net/sing-box/Makefile -O ./feeds/packages/net/sing-box/Makefile
p "OpenWrt-nikki"
rm -rf ./feeds/luci/applications/luci-app-nikki ./feeds/packages/net/nikki ./feeds/packages/net/mihomo
cp -rf ${otherdir}/openwrt-add/apps/OpenWrt-mihomo ./package/add/luci-app-nikki
rm -rf ./package/add/luci-app-nikki/mihomo-alpha
sed -i '/mihomo-alpha/d' ./package/add/luci-app-nikki/mihomo-meta/Makefile

p "MosDNS"
rm -rf ./feeds/luci/applications/luci-app-mosdns ./feeds/packages/utils/v2dat
rm -rf ./feeds/packages/net/{mosdns,v2ray-geodata}
cp -rf ${otherdir}/openwrt-add/apps/luci-app-mosdns ./package/add/luci-app-mosdns
cp -rf ${otherdir}/v2ray_geodata ./package/add/v2ray-geodata

p "Nlbw 带宽监控"
sed -i 's/services/network/g' ./feeds/luci/applications/luci-app-nlbwmon/root/usr/share/luci/menu.d/luci-app-nlbwmon.json
sed -i 's/services/network/g' ./feeds/luci/applications/luci-app-nlbwmon/htdocs/luci-static/resources/view/nlbw/config.js
p "Bandix 流量监控"
cp -rf ${otherdir}/openwrt-add/apps/{openwrt-bandix,luci-app-bandix} ./package/add/
p "终端 TTYD"
sed -i 's/services/system/g' ./feeds/luci/applications/luci-app-ttyd/root/usr/share/luci/menu.d/luci-app-ttyd.json

p "Podman"
cp -rf ${otherdir}/podman ./package/add/luci-app-podman
sed -i 's#admin/#&services/#g' ./package/add/luci-app-podman/htdocs/luci-static/resources/podman/model/{Pod.js,Image.js,Model.js,Container.js}
sed -i 's#admin/#&services/#g' ./package/add/luci-app-podman/htdocs/luci-static/resources/view/podman/{overview.js,container.js,pod.js,pod-tab/info.js}
sed -i 's#admin/#&services/#g' ./package/add/luci-app-podman/root/usr/share/luci/menu.d/luci-app-podman.json
rm -rf ./feeds/packages/utils/podman
cp -rf ${otherdir}/openwrt_pkg_25/utils/podman ./feeds/packages/utils/podman
rm -rf ./feeds/packages/utils/crun
cp -rf ${otherdir}/openwrt_pkg_25/utils/crun ./feeds/packages/utils/crun
cp -rf ${otherdir}/openwrt_pkg_25/net/aardvark-dns ./package/add/aardvark-dns
sed -i 's|\.\./\.\.|$(TOPDIR)/feeds/packages|g' ./package/add/aardvark-dns/Makefile
cp -rf ${otherdir}/openwrt_pkg_25/net/netavark ./package/add/netavark
sed -i 's|\.\./\.\.|$(TOPDIR)/feeds/packages|g' ./package/add/netavark/Makefile
rm -rf ./feeds/packages/utils/conmon
cp -rf ${otherdir}/openwrt_pkg_25/utils/conmon ./feeds/packages/utils/conmon
rm -rf ./feeds/packages/utils/catatonit
cp -rf ${otherdir}/openwrt_pkg_25/utils/catatonit ./feeds/packages/utils/catatonit

p "Filebrowser 文件管理器"
rm -rf ./feeds/luci/applications/luci-app-filebrowser-go ./feeds/packages/utils/filebrowser
cp -rf ${otherdir}/imm_luci_ma/applications/luci-app-filebrowser-go ./feeds/luci/applications/luci-app-filebrowser-go
cp -rf ${otherdir}/openwrt-add/legacy/openwrt_pkgs/filebrowser ./feeds/packages/utils/filebrowser
cp -rf ${otherdir}/imm_pkg_ma/utils/filebrowser/files ./feeds/packages/utils/filebrowser/
sed -i 's/sbin/bin/g' ./feeds/packages/utils/filebrowser/Makefile
sed -i '/\/usr\/bin\/filebrowser/a\\t$(INSTALL_DIR) $(1)/etc/config\n\t$(INSTALL_CONF) $(CURDIR)/files/filebrowser.config $(1)/etc/config/filebrowser\n\t$(INSTALL_DIR) $(1)/etc/init.d\n\t$(INSTALL_BIN) $(CURDIR)/files/filebrowser.init $(1)/etc/init.d/filebrowser' ./feeds/packages/utils/filebrowser/Makefile
p "DiskMan"
rm -rf ./feeds/luci/applications/luci-app-diskman
cp -rf ${otherdir}/diskman/luci-app-diskman ./package/add/luci-app-diskman
p "Samba4 网络共享"
sed -i 's/nas/services/g' ./feeds/luci/applications/luci-app-samba4/root/usr/share/luci/menu.d/luci-app-samba4.json
p "硬盘休眠"
sed -i 's/nas/services/g' ./feeds/luci/applications/luci-app-hd-idle/root/usr/share/luci/menu.d/luci-app-hd-idle.json


p "复制自定义文件目录"
cp -rf ${ffdir}/files ./files
mkdir -p ./files/etc/uci-defaults
cp -f ${ffdir}/scripts/lede/zzz-default-settings ./files/etc/uci-defaults/
p "banner"
sed -i 's/@WRT_DISTRIB@/LEDE/g' ./files/etc/banner


p "清理临时文件"
rm -rf ${otherdir}

p "容器内脚本结束"
