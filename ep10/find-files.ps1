<#
  find-files.ps1 — 一鍵找檔案（教學第 10 集「檔案躲貓貓」）
  口訣：翻箱（-Recurse）→ 篩選（-Filter／關鍵字）→ 排隊（依修改時間新到舊）
  鐵則：先列預覽清單、你按 Y 才複製、其他鍵取消、不刪除原檔、
        同名不覆寫（自動加編號）、寫 log 可復原。

  最簡單用法（右鍵「用 PowerShell 執行」，不用打任何參數）：
    1) 先輸入關鍵字（例如 預算；直接按 Enter = 全部）和副檔名
       （例如 pdf；直接按 Enter = 全部）；
    2) 預設掃描範圍：你的「文件」＋「下載」兩個資料夾，含所有子資料夾
       （-Recurse 翻箱）；不會掃整個硬碟，避免太慢也避免誤掃系統檔案；
    3) 先列預覽清單（編號／檔名／大小／修改時間／完整路徑），
       此時還沒有複製任何檔案；
    4) 輸入 Y 才把找到的檔案「複製」到桌面「找到的檔案」資料夾
       （原檔留在原地不動）；輸入其他任何鍵或直接按 Enter = 取消。
    安全上限：找到超過 100 個時只顯示前 20 個並請你縮小關鍵字，
    不會一次複製上百個檔案。

  進階用法（在 PowerShell 裡，先切到本檔案所在資料夾）：
    1) 只預覽清單，不複製任何檔案：
         .\find-files.ps1 -Preview
    2) 指定掃描資料夾、關鍵字、副檔名：
         .\find-files.ps1 -Folder "$HOME\Downloads" -Keyword "預算" -Preview
         .\find-files.ps1 -Folder "D:\我的檔案" -Extension pdf
    3) 指定複製目的地（預設桌面「找到的檔案」）：
         .\find-files.ps1 -OutFolder "$HOME\Desktop\找到的檔案"

  本集核心指令（影片逐字出現，可自己在終端機試）：
         Get-ChildItem -Recurse
         Get-ChildItem -Recurse -Filter "*.pdf"
         Get-ChildItem -Recurse | Where-Object { $_.Name -like "*預算*" }
         Get-ChildItem -Recurse -File | Sort-Object LastWriteTime -Descending
         Get-ChildItem -Recurse -File | Sort-Object Length -Descending |
             Select-Object Name, FullName, LastWriteTime

  若出現「因為這個系統上已停用指令碼執行」（ExecutionPolicy 執行原則）：
    不要把執行原則改成 Unrestricted（那等於把門全拆了）。
    只對這一次執行放行即可（Bypass 單次用法，關掉視窗就失效）：
         powershell -ExecutionPolicy Bypass -File .\find-files.ps1
    或只允許本機腳本（目前使用者範圍 CurrentUser）：
         Set-ExecutionPolicy -Scope CurrentUser RemoteSigned
    執行完想改回來：
         Set-ExecutionPolicy -Scope CurrentUser Restricted

  復原：本腳本只複製、不搬移、不刪除，原檔永遠留在原地。
  每次複製都會在目的地產生 find-files-log-時間.txt，逐行記錄
  「原路徑 -> 複製路徑」；不需要複製檔時照 log 刪掉複製檔即可，
  同名檔案會自動加 (1)、(2) 不覆寫。
#>
param(
    [string[]]$Folder,
    [string]$Keyword,
    [string]$Extension,
    [string]$OutFolder,
    [switch]$Preview
)

$MaxCopy = 100

Write-Host "== find-files：一鍵找檔案（教學第 10 集）==" -ForegroundColor Cyan
Write-Host "口訣：翻箱（-Recurse）-> 篩選（關鍵字／副檔名）-> 排隊（新到舊）"

# 預設掃描範圍：文件＋下載（只掃這兩個常用資料夾，不掃整個硬碟）
if (-not $Folder -or $Folder.Count -eq 0) {
    $docs = [Environment]::GetFolderPath('MyDocuments')
    if (-not $docs) { $docs = Join-Path $HOME 'Documents' }
    $Folder = @($docs, (Join-Path $HOME 'Downloads')) |
        Where-Object { $_ -and (Test-Path -LiteralPath $_) }
}
if (-not $OutFolder) {
    $desktop = [Environment]::GetFolderPath('Desktop')
    if (-not $desktop) { $desktop = Join-Path $HOME 'Desktop' }
    $OutFolder = Join-Path $desktop '找到的檔案'
}

# 右鍵無參數時互動輸入關鍵字／副檔名（空白 = 全部）
if (-not $PSBoundParameters.ContainsKey('Keyword')) {
    $Keyword = Read-Host "`n輸入關鍵字（例如 預算；直接按 Enter = 全部）"
}
if (-not $PSBoundParameters.ContainsKey('Extension')) {
    $Extension = Read-Host "輸入副檔名（例如 pdf；直接按 Enter = 全部）"
}
$Keyword = "$Keyword".Trim()
$Extension = "$Extension".Trim().TrimStart('.').ToLowerInvariant()

Write-Host "`n[步驟 1/4] 翻箱掃描（Get-ChildItem -Recurse）："
foreach ($root in $Folder) { Write-Host "    - $root（含所有子資料夾）" }
if ($Keyword) { Write-Host "    關鍵字篩選：檔名包含「$Keyword」" }
if ($Extension) { Write-Host "    副檔名篩選：.$Extension" }
if (-not $Keyword -and -not $Extension) { Write-Host "    未設篩選：列出全部檔案（建議加關鍵字縮小範圍）" }

$roots = @($Folder | Where-Object { Test-Path -LiteralPath $_ })
if ($roots.Count -eq 0) {
    Write-Host "找不到要掃描的資料夾，請用 -Folder 指定實際路徑。" -ForegroundColor Red
    Read-Host '按 Enter 關閉視窗'
    exit 1
}

# 翻箱：遞迴列出所有檔案；跳過捷徑、本腳本、舊 log、目的地資料夾本身
$all = @()
foreach ($root in $roots) {
    $all += @(Get-ChildItem -LiteralPath $root -Recurse -File -ErrorAction SilentlyContinue |
        Where-Object {
            $_.Extension -ne '.lnk' -and
            $_.FullName -ne $PSCommandPath -and
            $_.Name -notlike 'find-files-log-*.txt' -and
            -not $_.FullName.StartsWith($OutFolder, [StringComparison]::OrdinalIgnoreCase)
        })
}

# 篩選：副檔名（等同 -Filter "*.pdf"）＋關鍵字（Where-Object { $_.Name -like "*關鍵字*" }）
$found = @($all | Where-Object {
    (-not $Extension -or $_.Extension.TrimStart('.').ToLowerInvariant() -eq $Extension) -and
    (-not $Keyword -or $_.Name -like "*$Keyword*")
} | Sort-Object LastWriteTime -Descending)

Write-Host "`n[步驟 2/4] 篩選＋排隊完成：共找到 $($found.Count) 個（依修改時間新到舊）"
Write-Host "[步驟 3/4] 預覽清單（還沒有複製任何檔案）："
$show = if ($found.Count -gt $MaxCopy) { $found[0..19] } else { $found }
for ($i = 0; $i -lt $show.Count; $i++) {
    $f = $show[$i]
    $sizeText = if ($f.Length -ge 1MB) { "{0:N1} MB" -f ($f.Length / 1MB) }
                elseif ($f.Length -ge 1KB) { "{0:N1} KB" -f ($f.Length / 1KB) }
                else { "$($f.Length) B" }
    Write-Host ("    [{0}] {1}  （{2}，{3}）" -f ($i + 1), $f.Name, $sizeText, $f.LastWriteTime.ToString('yyyy-MM-dd HH:mm'))
    Write-Host ("         {0}" -f $f.FullName)
}

if ($found.Count -eq 0) {
    Write-Host "沒有找到符合的檔案。換個關鍵字，或用 -Folder 指定其他資料夾再試。"
    Read-Host '按 Enter 關閉視窗'
    exit 0
}
if ($found.Count -gt $MaxCopy) {
    Write-Host "`n找到 $($found.Count) 個，超過安全上限 $MaxCopy 個，只顯示前 20 個。" -ForegroundColor Yellow
    Write-Host "請縮小關鍵字或指定副檔名後重新執行，本次沒有複製任何檔案。"
    Read-Host '按 Enter 關閉視窗'
    exit 0
}
if ($Preview) {
    Write-Host "`n[預覽模式] 以上只是清單，沒有複製任何檔案。"
    Write-Host "想真的複製到「$OutFolder」，拿掉 -Preview 再執行一次（或右鍵直接執行）。"
    Read-Host '按 Enter 關閉視窗'
    exit 0
}

$answer = Read-Host "`n[步驟 4/4] 輸入 Y 把這 $($found.Count) 個檔案複製到「$OutFolder」（原檔不動）；其他鍵取消"
if ($answer -ne 'Y' -and $answer -ne 'y') {
    Write-Host "已取消，沒有複製任何檔案。"
    Read-Host '按 Enter 關閉視窗'
    exit 0
}

if (-not (Test-Path -LiteralPath $OutFolder)) {
    New-Item -ItemType Directory -Path $OutFolder | Out-Null
}
$logPath = Join-Path $OutFolder ("find-files-log-{0}.txt" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
@("# find-files 複製紀錄 $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')",
  "# 本腳本只複製、不刪除原檔；不需要複製檔時照下面每一行刪掉右邊的複製檔即可") |
    Set-Content -LiteralPath $logPath -Encoding UTF8

$copied = 0
$failed = 0
$index = 0
foreach ($item in $found) {
    $index++
    $dest = Join-Path $OutFolder $item.Name
    $n = 1
    while (Test-Path -LiteralPath $dest) {
        $dest = Join-Path $OutFolder ("{0} ({1}){2}" -f $item.BaseName, $n, $item.Extension)
        $n++
    }
    try {
        Write-Host ("    [{0}/{1}] 複製：{2} -> {3}" -f $index, $found.Count, $item.Name, (Split-Path $dest -Leaf))
        Copy-Item -LiteralPath $item.FullName -Destination $dest -ErrorAction Stop
        Add-Content -LiteralPath $logPath -Encoding UTF8 -Value ("{0} -> {1}" -f $item.FullName, $dest)
        $copied++
    }
    catch {
        Write-Host ("    [{0}/{1}] 失敗（原檔不動）：{2} — {3}" -f $index, $found.Count, $item.Name, $_.Exception.Message) -ForegroundColor Red
        $failed++
    }
}

Write-Host "`n== 完成彙總 ==" -ForegroundColor Green
Write-Host "共找到 $($found.Count) 個，複製 $copied 個，失敗 $failed 個，刪除 0 個，原檔全部留在原地。"
Write-Host "複製目的地：$OutFolder"
Write-Host "複製紀錄（可復原依據）：$logPath"
Read-Host '按 Enter 關閉視窗'
