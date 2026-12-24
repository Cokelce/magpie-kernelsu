# Magpie KernelSU v1.0.1

> 上游：[yetone/magpie 中文 README](https://github.com/yetone/magpie/blob/v0.1.6738/README.zh-CN.md) · [英文 README](https://github.com/yetone/magpie/blob/v0.1.6738/README.md) · [上游项目](https://github.com/yetone/magpie)

非官方 Android ARM64 封装。用 KernelSU 启动 Magpie，在手机浏览器管理供应商，让兼容 OpenAI 的客户端通过本机网关使用模型。无需 Termux 或 Debian。上游核心由 yetone 提供，许可见 [LICENSE.magpie](LICENSE.magpie)。

## 下载与安装

1. 在 [Releases](https://github.com/Cokelce/magpie-kernelsu/releases) 下载 `Magpie-KSU-v1.0.1-final.zip`，不要刷 GitHub 自动生成的 Source code 压缩包。源码仓库不含核心二进制。
2. 需要已授权的 KernelSU、ARM64、KernelSU BusyBox（含 flock）、支持降权运行的 su 和 Android toybox nc。先私下备份下表中的数据与配置。
3. KernelSU → 模块 → 从本地安装，选择 ZIP，成功后重启。等待系统启动完成，再点模块的「操作」或「执行」，选择可信浏览器。
4. 进入「供应商」添加自己的 API 或授权账号，获取模型并测试。可在「路由组」中组合多个模型。模块不提供账号、密钥或免费额度。

**v1.0.1 实机记录**：已在一加 15（Android 17，KernelSU）上刷入成功。其他机型及全新安装场景尚未验证。旧 RC3 的 versionCode 为 673806，高于本包的 10001，管理器可能不会提示升级。不要为了更新先清除数据。安装失败请保留脱敏后的报错。

## 端口与客户端

|用途|本机地址|
|---|---|
|WebUI 管理页|`http://127.0.0.1:3430`|
|OpenAI 兼容 Base URL|`http://127.0.0.1:3425/v1`|
|模型列表|`http://127.0.0.1:3425/v1/models`|

客户端选择 OpenAI 兼容协议，填写 Base URL，在 Magpie 网关中创建并填写调用密钥，然后刷新模型。若客户端自动补 `/v1`，只填 `http://127.0.0.1:3425`。管理密钥不是 API 密钥。回环地址不等于鉴权，建议开启网关访问控制，不要直接暴露到公网。

## 文件位置（需 Root）

|用途|路径|
|---|---|
|WebUI 管理密钥|`/data/local/magpie_ksu/web.key`|
|账号、插件、路由及使用记录|`/data/local/magpie_ksu/home/`|
|实际运行的核心|`/data/local/magpie_ksu/core-6738/magpie`|
|模块运行日志|`/data/adb/modules/magpie_ksu/run.log`|
|上次轮换保留的日志|`/data/adb/modules/magpie_ksu/previous.log`|
|日志配置|`/data/adb/modules/magpie_ksu/log.conf`|
|清理计时记录|`/data/adb/modules/magpie_ksu/log.epoch`|

首次启动若没有密钥，模块在本机随机生成 32 位十六进制密钥。更换浏览器或看到 401 时，先点模块「操作」重新登录；也可在本机登录页输入 `web.key` 中的值。不要公开密钥、带 `?k=` 的链接、运行日志、账号目录或备份。请勿直接把已安装模块目录压缩分享。

## 日志设置

打开 [log.conf](log.conf)，只修改等号右边的数字，保留中文注释。下次检查重新读取，无需重启。

```ini
LOG_MAX_MB=5            # 1–1024 MiB
LOG_KEEP_DAYS=7         # 1–365 天
LOG_CHECK_INTERVAL=600  # 30–86400 秒
LOG_BACKUP_KB=256       # 1–1024 KiB
```

每 10 分钟检查一次，达到 5 MiB 或距上次清理满 7 天时，保留末尾 256 KiB 到 previous.log，再清空 run.log。不是硬性上限，不清理 Magpie 自身的用量记录。

## 更新与排错

- 内置基准核心为 [v0.1.6738](https://github.com/yetone/magpie/releases/tag/v0.1.6738)。核心可通过 Magpie 自身更新，通常无需重新打包模块。目录名和 KernelSU 版本号不代表实际核心版本，请在「关于」中查看。模块脚本升级则需刷入新的模块包。
- 无法打开时检查 run.log、端口占用、Root 授权及依赖。模块以 Android shell UID 运行，非普通应用沙箱。不要同时启动其他 Magpie 实例。
- 卸载前先禁用模块并重启。卸载会移除模块内日志和配置，但 `/data/local/magpie_ksu/` 内的账号等数据会保留。转让设备前请自行妥善清理。

## 校验

v1.0.1 安装包 SHA-256：`aa1c1ff9da180e98d5cc886d3c0853ac30d4e7f83230b7fc9c9c76d5f09f9061`。如需自行打包，下载上游对应版本的 `magpie-cli-android-arm64`，校验摘要与 `customize.sh` 一致后命名为 `magpie`，将它与仓库的四个脚本、module.prop、log.conf、README.md、LICENSE.magpie 一并放在 ZIP 根目录。不要包含 `.git` 或运行数据。
