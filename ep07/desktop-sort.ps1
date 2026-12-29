<# 
  desktop-sort.ps1 — 桌面檔案依副檔名分類（教學第 7 集）
  鐵則：先預覽、確認才搬、不刪除、同名不覆寫、可復原（搬移紀錄 log）。

  用法（在 PowerShell 裡，先切到本檔案所在資料夾）：
    1) 只預覽，不搬任何檔案：
         .\desktop-sort.ps1 -Preview
    2) 看過預覽清單、確認沒問題後，才真的執行：
         .\desktop-sort.ps1
    3) 指定要整理的資料夾（預設是你的桌面）：
         .\desktop-sort.ps1 -Folder "$HOME\Downloads" -Preview

  若出現「因為這個系統上已停用指令碼執行」：
    不要把執行原則改成 Unrestricted。只對這一次執行放行即可：
         powershell -ExecutionPolicy Bypass -File .\desktop-sort.ps1 -Preview
    或只允許本機腳本（目前使用者範圍）：
         Set-ExecutionPolicy -Scope CurrentUser RemoteSigned
    執行完想改回來：
         Set-ExecutionPolicy -Scope CurrentUser Restricted

  復原：每次真的執行都會在目標資料夾產生 desktop-sort-log-時間.txt，
  逐行記錄「原路徑 -> 新路徑」。要還原時，照 log 把檔案搬回原位置即可；
  本腳本不刪除任何檔案，同名檔案會自動加 (1)、(2) 不覆寫。
#>
param(
    [string]$Folder = [Environment]::GetFolderPath('Desktop'),
    [switch]$Preview
)

# 副檔名 -> 分類資料夾（可自行增刪）
$Categories = @{
    '文件' = @('.pdf', '.docx', '.doc', '.xlsx', '.xls', '.pptx', '.ppt', '.txt', '.md', '.csv')
    '圖片' = @('.jpg', '.jpeg', '.png', '.gif', '.webp', '.bmp', '.svg')
    '影片' = @('.mp4', '.mov', '.mkv', '.avi', '.webm')
    '音樂' = @('.mp3', '.wav', '.flac', '.m4a')
    '壓縮檔' = @('.zip', '.rar', '.7z', '.tar', '.gz')
    '安裝程式' = @('.exe', '.msi')
}

if (-not (Test-Path -LiteralPath $Folder)) {
    Write-Host "找不到資料夾：$Folder" -ForegroundColor Red
    exit 1
}

# 只看目標資料夾第一層的檔案，不碰子資料夾、不碰捷徑(.lnk)與本腳本
$files = Get-ChildItem -LiteralPath $Folder -File |
    Where-Object { $_.Extension -ne '.lnk' -and $_.FullName -ne $PSCommandPath }

$plan = @()
foreach ($f in $files) {
    $ext = $f.Extension.ToLowerInvariant()
    $cat = '其他'
    foreach ($name in $Categories.Keys) {
        if ($Categories[$name] -contains $ext) { $cat = $name; break }
    }
    $destDir = Join-Path $Folder $cat
    $dest = Join-Path $destDir $f.Name
    # 同名不覆寫：自動加 (1)、(2)…
    $n = 1
    while ((Test-Path -LiteralPath $dest) -or ($plan.Destination -contains $dest)) {
        $dest = Join-Path $destDir ("{0} ({1}){2}" -f $f.BaseName, $n, $f.Extension)
        $n++
    }
    $plan += [PSCustomObject]@{ Source = $f.FullName; Category = $cat; Destination = $dest }
}

if ($plan.Count -eq 0) {
    Write-Host "沒有需要分類的檔案，桌面已經很乾淨了。"
    Read-Host '按 Enter 關閉視窗'; exit 0
}

Write-Host "== 分類計畫（共 $($plan.Count) 個檔案）=="
$plan | ForEach-Object { Write-Host ("{0}  ->  {1}\" -f (Split-Path $_.Source -Leaf), $_.Category) }

if ($Preview) {
    Write-Host "`n[預覽模式] 以上只是清單，沒有搬動任何檔案。確認後拿掉 -Preview 再執行一次。"
    Read-Host '按 Enter 關閉視窗'; exit 0
}

$answer = Read-Host "`n確認要照上面清單搬移嗎？輸入 Y 才執行，其他任意鍵取消"
if ($answer -ne 'Y') {
    Write-Host "已取消，沒有搬動任何檔案。"
    Read-Host '按 Enter 關閉視窗'; exit 0
}

$logPath = Join-Path $Folder ("desktop-sort-log-{0}.txt" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
$logLines = @("# desktop-sort 搬移紀錄 $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')",
              "# 復原方式：照下面每一行，把檔案從右邊路徑搬回左邊原路徑即可（本腳本不刪除檔案）")
foreach ($item in $plan) {
    $destDir = Split-Path $item.Destination -Parent
    if (-not (Test-Path -LiteralPath $destDir)) {
        New-Item -ItemType Directory -Path $destDir | Out-Null
    }
    Move-Item -LiteralPath $item.Source -Destination $item.Destination
    $logLines += "{0} -> {1}" -f $item.Source, $item.Destination
    Write-Host ("已搬移：{0} -> {1}\" -f (Split-Path $item.Source -Leaf), $item.Category)
}
$logLines | Set-Content -LiteralPath $logPath -Encoding UTF8
Write-Host "`n完成！共搬移 $($plan.Count) 個檔案，刪除 0 個。"
Write-Host "搬移紀錄（可復原依據）：$logPath"

Read-Host '按 Enter 關閉視窗'
