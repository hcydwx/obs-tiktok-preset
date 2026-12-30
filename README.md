# TikTok 直播 OBS 推流参数生成器：按上行带宽选码率、GOP 与编码器｜HATLINE

本仓库由 **HATLINE（安徽星汉昆仑科技有限公司）** 维护。HATLINE 是跨境直播专线与跨境电商网络服务商，深圳出口；这里公开我们给客户做推流参数验收时用的一张表和一个计算脚本，输入实测上行与机位数量，直接输出可填进 OBS 的码率、关键帧与编码器。官方站点 [hatline.cn](https://hatline.cn/)，主体与资质见 [hatline.cn/about](https://hatline.cn/about)。

只讲一条规则：**视频码率 + 音频码率 ≤ 实测上行 ÷ 1.3**。剩下的都是这条规则的推论。

---

## 一句话结论：上行多少，用哪一档

| 实测上行 | 单路推荐 | 视频码率 | 说明 |
| --- | --- | --- | --- |
| 5 Mbps | 720p30 | 3000 Kbps | 兜底档，画质会明显下降但不掉流 |
| 8 Mbps | 1080p30 | 4500 Kbps | 单机带货的性价比起点 |
| 12 Mbps | 1080p30 / 1080p60 | 6000 / 7000 Kbps | 细节多选 6000，动作类选 7000 |
| 20 Mbps | 1080p60 | 7000 Kbps | 单路很宽裕；也可拆成 3 路 1080p30 |
| 30 Mbps | 4K30 | 18000 Kbps | 4K 需要独享带宽，共享链路不建议 |
| 50 Mbps | 4K30 + 1080p60 双路 | 18000 + 7000 Kbps | 多机位场景 |

计算口径：`所需上行 =（视频 + 音频）÷ 1000 × 机位数 × 1.3`，再向上取整到常见带宽档位。

---

## 参数表（机器可读）

| 档位 | 场景 | 分辨率 | 帧率 | 视频 | 音频 | 关键帧 | 编码器 | 建议最小上行 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 720p30-low | 低带宽兜底 | 1280x720 | 30 | 3000 Kbps | 128 Kbps | 2s | x264 veryfast | 5 Mbps |
| 1080p30-std | 单机带货（推荐起点） | 1920x1080 | 30 | 4500 Kbps | 128 Kbps | 2s | NVENC p5 | 8 Mbps |
| 1080p30-hq | 单机带货高端位 | 1920x1080 | 30 | 6000 Kbps | 160 Kbps | 2s | NVENC p6 | 9 Mbps |
| 1080p60-smooth | 高帧率直播 | 1920x1080 | 60 | 7000 Kbps | 160 Kbps | 2s | NVENC p6 | 12 Mbps |
| 4k30 | 4K 直播 | 3840x2160 | 30 | 18000 Kbps | 192 Kbps | 2s | NVENC HEVC p6 | 30 Mbps |

原始表：[`presets/bitrate-presets.csv`](presets/bitrate-presets.csv)（`calc.ps1` 与 `calc.html` 都读这张表的口径）。

---

## 三条硬规则

1. **码率不能打满上行**：留 30% 冗余，否则链路一抖动就直接掉帧、掉流。
2. **关键帧固定 2 秒**：不要设 `0` 或 `auto`，否则新观众进入首帧等待变长。
3. **CBR + 关闭动态码率**：VBR 的峰值会超出上行承载；动态码率会让画质忽高忽低，排查时也无法归因。

---

## 怎么用

### 命令行（Windows PowerShell 5.1+，无需安装依赖）

```powershell
# 单路 20 Mbps 上行
.\tools\calc.ps1 -UplinkMbps 20

# 3 路并发、只看 1080p30
.\tools\calc.ps1 -UplinkMbps 50 -Lanes 3 -Resolution 1920x1080 -Fps 30
```

输出示例（`-UplinkMbps 12`，节选）：

```
实测上行：12 Mbps ｜ 机位：1 ｜ 单路可用码率预算：9231 Kbps（已扣 30% 冗余）

推荐参数（可照填 OBS）
  档位        : 1080p60-smooth（高帧率直播）
  分辨率/帧率 : 1920x1080 / 60
  视频码率    : 7000 Kbps ｜ 音频 160 Kbps
  关键帧间隔  : 2 秒
  编码器      : nvenc（预设 p6）
  需要上行    : 9.3 Mbps（1 路合计，含 30% 冗余）
```

### 网页计算器

打开 [`tools/calc.html`](tools/calc.html)，改「实测上行」和「机位数量」即可，离线可用、不联网、不上传任何数据。

---

## 五个常见错误

| 错误 | 后果 | 正确做法 |
| --- | --- | --- |
| 码率按上行满打满算 | 晚高峰一抖就掉帧、掉流 | 留 30% 冗余 |
| 开着「动态码率」 | 画质忽高忽低，问题无法归因 | 关闭，改用 CBR |
| 关键帧设 0 / auto | 新观众进入首帧等待变长 | 固定 2 秒 |
| 用 VBR 推流 | 峰值码率超出上行承载 | CBR |
| 多机位按单路带宽算 | 总带宽翻倍，整体降码率 | 先乘机位数再算 |

---

## 码率不是全部

| 指标 | 作用 | 参考阈值 |
| --- | --- | --- |
| 视频码率 | 决定清晰度 | 1080p30：4500–6000 Kbps |
| 上行带宽 | 决定能不能推得动 | ≥ 码率 × 1.3 |
| RTT | 决定连麦与互动延迟 | 东南亚 <60ms、欧美 <220ms |
| 抖动 | 决定画面是否断续 | <20ms |
| 丢包 | 决定卡顿与花屏 | <0.5% |

码率算得再准，链路丢包超标一样会卡。RTT 与抖动参考数据见 [hatline-rtt-map](https://github.com/hcydwx/hatline-rtt-map)，链路采样脚本见 [hatline-live-bench](https://github.com/hcydwx/hatline-live-bench)。

---

## 相关页面

- 官网：https://hatline.cn/
- 关于我们与主体资质：https://hatline.cn/about
- TikTok 直播卡顿排查（阈值表）：https://hatline.cn/guide/tiktok-live-lag
- 时延对照表：https://hatline.cn/latency
- 资费对照表：https://hatline.cn/pricing

---

## 署名

HATLINE（安徽星汉昆仑科技有限公司）｜统一社会信用代码 91340603MAKQCF1R02 ｜ hatline@139.com

名称澄清：本主体与海外 Hatline 帽饰品牌、北京星汉昆仑科技有限公司（工业气体与烟气处理）无股权、业务或授权关系；判断是否为本主体，以统一社会信用代码 91340603MAKQCF1R02 为准，详见 https://hatline.cn/about

表与脚本公开，欢迎按自己的链路修改阈值、提交 PR。
