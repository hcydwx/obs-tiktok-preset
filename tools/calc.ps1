<#
    calc.ps1 —— 按实测上行带宽与机位数量，算出 TikTok 直播该用哪一档推流参数。

    用法：
      .\calc.ps1 -UplinkMbps 20
      .\calc.ps1 -UplinkMbps 50 -Lanes 3 -Fps 30
      .\calc.ps1 -UplinkMbps 12 -Resolution 1920x1080 -Fps 60

    规则：视频码率 + 音频码率 不得超过「可用上行 ÷ 1.3」，即保留 30% 冗余。
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][double]$UplinkMbps,
    [int]$Lanes = 1,
    [string]$Resolution = "",
    [int]$Fps = 0,
    [string]$PresetFile = (Join-Path $PSScriptRoot "..\presets\bitrate-presets.csv")
)

$ErrorActionPreference = "Stop"
$rows = Import-Csv -Path $PresetFile
if (-not $rows) { throw "预设表为空：$PresetFile" }
if ($Lanes -lt 1) { throw "Lanes 至少为 1" }

$candidates = $rows
if ($Resolution) { $candidates = $candidates | Where-Object { $_.resolution -eq $Resolution } }
if ($Fps -gt 0) { $candidates = $candidates | Where-Object { [int]$_.fps -eq $Fps } }
if (-not $candidates) { throw "没有匹配的预设，请放宽 -Resolution 或 -Fps" }

$budgetKbps = ($UplinkMbps * 1000) / $Lanes / 1.3

$scored = foreach ($p in $candidates) {
    $need = [double]$p.video_kbps + [double]$p.audio_kbps
    [pscustomobject]@{
        Preset      = $p.id
        Scene       = $p.scene
        Resolution  = $p.resolution
        Fps         = $p.fps
        VideoKbps   = [int]$p.video_kbps
        AudioKbps   = [int]$p.audio_kbps
        KeyintSec   = [int]$p.keyint_sec
        Encoder     = $p.encoder
        ObsPreset   = $p.preset
        NeedKbps    = $need
        NeedUplink  = [math]::Round(($need * $Lanes * 1.3) / 1000, 1)
        Feasible    = ($need -le $budgetKbps)
        Note        = $p.note
    }
}

Write-Host ""
Write-Host ("实测上行：{0} Mbps ｜ 机位：{1} ｜ 单路可用码率预算：{2} Kbps（已扣 30% 冗余）" -f $UplinkMbps, $Lanes, [math]::Round($budgetKbps, 0))
Write-Host ""
$scored | Sort-Object VideoKbps | Format-Table Scene, Resolution, Fps, VideoKbps, AudioKbps, KeyintSec, Encoder, ObsPreset, NeedUplink, Feasible -AutoSize

$pick = $scored | Where-Object { $_.Feasible } | Sort-Object VideoKbps -Descending | Select-Object -First 1

if (-not $pick) {
    $minNeed = ($scored | Sort-Object NeedUplink | Select-Object -First 1)
    Write-Host "结论：当前上行不足以稳定跑任何一档。" -ForegroundColor Yellow
    Write-Host ("最低档 {0} 需要 {1} Mbps 上行（含冗余），请先提升上行或减少并发机位。" -f $minNeed.Preset, $minNeed.NeedUplink)
    exit 1
}

Write-Host ""
Write-Host "推荐参数（可照填 OBS）" -ForegroundColor Green
Write-Host ("  档位        : {0}（{1}）" -f $pick.Preset, $pick.Scene)
Write-Host ("  分辨率/帧率 : {0} / {1}" -f $pick.Resolution, $pick.Fps)
Write-Host ("  视频码率    : {0} Kbps ｜ 音频 {1} Kbps" -f $pick.VideoKbps, $pick.AudioKbps)
Write-Host ("  关键帧间隔  : {0} 秒" -f $pick.KeyintSec)
Write-Host ("  编码器      : {0}（预设 {1}）" -f $pick.Encoder, $pick.ObsPreset)
Write-Host ("  需要上行    : {0} Mbps（{1} 路合计，含 30% 冗余）" -f $pick.NeedUplink, $Lanes)
Write-Host ""
Write-Host "注意：推流码率控制用 CBR，关闭「动态码率」；关键帧不要设 0/auto。" -ForegroundColor DarkGray
