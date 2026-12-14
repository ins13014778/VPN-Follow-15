# VPN Follow 15

KernelSU 多内核共享模块，适用于 Android ARM64。手机连接支持的 VPN 后，可让 Wi-Fi 热点、USB 和以太网共享设备跟随手机代理。订阅和节点由客户端管理。

**[下载安装包](https://github.com/ins13014778/VPN-Follow-15/releases/latest)** · [版本记录](CHANGELOG.md) · [更新清单](update.json)

## 使用

1. 在 KernelSU 安装 Release 中的 VPNFollow15 版本 ZIP，方便时重启。GitHub 自动生成的源码包不含内核。
2. 在模块列表点击「打开」。选中内核，设置共享范围与连接检测间隔，点「保存并应用」。通常在下一次检测生效，网络切换可能短暂断流。
3. 手机开启 VPN 并按需启用热点。面板展示转发规则状态，不能代替出口测试。安装或更新时会迁移旧版内核选择。
4. 面板可手动检查更新。KernelSU 通过 module.prop 中的 updateJson 读取版本，升级操作由用户确认。

![手机界面示例](preview.png)

| 模式 | 路径 |
| --- | --- |
| 自动 | 优先复用 Android VPN，只有独立 SOCKS 时使用 hev |
| sing-box、Mihomo、hev | 通过客户端本地 SOCKS5 转发，找不到匹配监听时回退 Android VPN |
| 暂停 | 撤销本模块管理的规则，保留手机原有 VPN 和热点 |

当前预设的本地端口为 FlClash 17891、Clash Meta 17892、Clash Meta Root Recovery 17893、v2rayNG F-Droid 10808、Web3 7890。请按需在客户端中设置。独立 SOCKS 路径要求只有一个匹配的前台服务。原生 Root 共享由客户端自行控制。

## 域名分流

选择 sing-box 后可以开启国内域名直连。先匹配自定义交给客户端，再匹配自定义强制直连，然后检查国内域名表，其余走客户端。此策略使用域名后缀，无法按电脑上运行的应用名分流。直接连接会暴露本地出口给匹配站点，并向 223.5.5.5 解析这些域名。加密 DNS、已有连接和电脑自己的代理可能影响匹配。针对小米 15 环境选择的路由标记在其他设备上可能无效。

内置 [MetaCubeX/meta-rules-dat 域名表](https://github.com/MetaCubeX/meta-rules-dat/tree/65820cfb63f4af5b91ab2effc5cdc0213e3a4935/geo/geosite) 的固定快照，随模块更新。上游项目采用 GPL-3.0，许可文本见 module/LICENSE-mihomo。

## GitHub 规则库

打开「域名分流」中的 GitHub 规则库。日常、游戏、开发按钮会切到 sing-box 并填入一组建议值。确认后点保存。跟随客户端可清除预设选择，保留手写域名。中国域名表是基础策略，其余 9 组可以分别选不指定、直连、交给客户端或拦截。优先级为手写交给客户端、手写直连、面板中从上到下的各组、国内域名表、交给客户端。交给客户端时是否使用海外出口取决于客户端自己的规则。

- 日常优先直连 Apple 中国、微软中国和国内影音。
- 游戏优先直连 Steam 中国、国内游戏和国内影音。
- 开发直连微软中国，GitHub、Google 和 OpenAI 交给客户端。
- 广告域名默认不拦截。拦截可能导致某些页面、视频或登录异常。

「规则更新 → 一键拉取」从 MetaCubeX/meta-rules-dat 的 sing 分支获取提交与文件树，仅下载本地快照和上游哈希不同的表。校验 Git blob ID 并用随包 sing-box 逐份反编译通过后才切换。更新会沿用已保存的设置。出现新版本后可回退。重刷模块恢复随包快照。仅接受内置的上游列表，不执行远端脚本。

## 内核更新

在「内核更新」中分别查询 sing-box 和 Mihomo 的 GitHub 官方稳定版。发现更高版本时可点击下载更新。更新器仅匹配指定上游的 Android ARM64 文件，检查 GitHub 资产大小、SHA256、解压限制和程序版本。校验成功后原子切换版本记录，保留上一版供手动回退。依赖系统 curl 和 GitHub 连接。检查更新不会静默安装。

更换正在使用的内核时连接可能重建。若新版不兼容，点回退或选自动。重新刷入模块会恢复模块内置的内核。hev 目前随模块更新。

## 注意

- 在小米 15 上开发。不同系统的网络接口、防火墙、硬件卸载与管理器版本可能影响兼容性。只在可信网络和已授权设备上运行。
- 当前主要转发 IPv4，限制共享接口的 IPv6 转发和本机 IPv6 DNS 旁路。不是断网保护工具，切换、断开或异常时流量可能直连。独立模式仅针对主用户普通应用，排除代理自身。关闭共享开关不会关闭系统热点。
- 模块使用路由表 48765 与优先级 10870–10873。出现异常可先在面板暂停，或在 KernelSU 禁用模块并重启。
- 只发布代码和干净构建包。不要提交运行目录里的订阅、日志、缓存、规则记录或设备配置。

## 构建和上游

需要 Python 3.10+ 和 Go 1.26。运行 `python build.py` 校验官方 ARM64 内核并构建 ZIP。未修改的上游程序和对应源码如下，许可文件见 module 目录。

- [sing-box 1.14.9 源码](https://github.com/SagerNet/sing-box/tree/v1.14.9) · [原始发布](https://github.com/SagerNet/sing-box/releases/tag/v1.14.9)
- [Mihomo 1.19.35 源码](https://github.com/MetaCubeX/mihomo/tree/v1.19.35) · [原始发布](https://github.com/MetaCubeX/mihomo/releases/tag/v1.19.35)
- [hev-socks5-tunnel 2.21.0 源码](https://github.com/heiher/hev-socks5-tunnel/tree/2.21.0) · [原始发布](https://github.com/heiher/hev-socks5-tunnel/releases/tag/2.21.0)
