<#
  preview-select-sort.ps1 — 預覽後自選檔案進分類資料夾（教學第 9 集進階版）
  鐵則：先列編號預覽清單、你選哪幾個才搬哪幾個、沒選的不動、
        不刪除、同名不覆寫、寫 log 可復原。

  最簡單用法（右鍵「用 PowerShell 執行」，不用打任何參數）：
    1) 先列出編號預覽清單（預設整理你的「下載」資料夾）：
       編號 / 檔名 / 建議分類資料夾；
    2) 輸入要搬的編號：多選如 1,3,5，範圍如 2-4，也可以混用 1,3-5；
       輸入 A 全選；直接按 Enter 或輸入 Q 取消（不動任何檔案）；
    3) 只搬被選的檔案，過程逐步顯示，結尾顯示彙總並停住，
       按 Enter 才關閉視窗。

  進階用法（在 PowerShell 裡，先切到本檔案所在資料夾）：
    1) 只預覽編號清單，不搬任何檔案：
         .\preview-select-sort.ps1 -Preview
    2) 指定要整理的資料夾：
         .\preview-select-sort.ps1 -Folder "$HOME\Downloads"
         .\preview-select-sort.ps1 -Folder "D:\我的檔案" -Preview

  若出現「因為這個系統上已停用指令碼執行」（ExecutionPolicy 執行原則）：
    不要把執行原則改成 Unrestricted（那等於把門全拆了）。
    只對這一次執行放行即可（Bypass 單次用法，關掉視窗就失效）：
         powershell -ExecutionPolicy Bypass -File .\preview-select-sort.ps1
    或只允許本機腳本（目前使用者範圍 CurrentUser）：
         Set-ExecutionPolicy -Scope CurrentUser RemoteSigned
    執行完想改回來：
         Set-ExecutionPolicy -Scope CurrentUser Restricted

  復原：每次真的搬移都會在目標資料夾產生 preview-select-sort-log-時間.txt，
  逐行記錄「原路徑 -> 新路徑」。要還原時，照 log 把檔案搬回原位置即可；
  本腳本不刪除任何檔案，同名檔案會自動加 (1)、(2) 不覆寫。
#>
param(
    [string]$Folder = (Join-Path $HOME 'Downloads'),
    [switch]$Preview
)

# 副檔名 -> 分類資料夾（可自行增刪；沒列到的副檔名一律進「其他」）
$Categories = [ordered]@{
    '文件'   = @('.pdf', '.docx', '.doc', '.xlsx', '.xls', '.pptx', '.ppt', '.txt', '.md', '.csv')
    '圖片'   = @('.jpg', '.jpeg', '.png', '.gif', '.webp', '.bmp', '.svg')
    '影片'   = @('.mp4', '.mov', '.mkv', '.avi', '.webm')
    '壓縮檔' = @('.zip', '.rar', '.7z', '.tar', '.gz')
}

Write-Host "== preview-select-sort：預覽後自選檔案（教學第 9 集）==" -ForegroundColor Cyan
Write-Host "[步驟 1/4] 掃描資料夾：$Folder"

if (-not (Test-Path -LiteralPath $Folder)) {
    Write-Host "找不到資料夾：$Folder" -ForegroundColor Red
    Write-Host "請確認路徑，或用 -Folder 指定要整理的資料夾。"
    Read-Host '按 Enter 關閉視窗'
    exit 1
}

# 只看目標資料夾第一層的檔案：不碰子資料夾、不碰捷徑(.lnk)、
# 不碰本腳本本身、也不碰以前的搬移紀錄 log；依檔名排序，編號才穩定
$files = @(Get-ChildItem -LiteralPath $Folder -File |
    Where-Object {
        $_.Extension -ne '.lnk' -and
        $_.FullName -ne $PSCommandPath -and
        $_.Name -notlike 'preview-select-sort-log-*.txt' -and
        $_.Name -notlike 'folder-sort-log-*.txt'
    } | Sort-Object Name)

Write-Host "[步驟 2/4] 依副檔名分組（Group-Object Extension）："
if ($files.Count -gt 0) {
    $files | Group-Object Extension | Sort-Object Count -Descending |
        ForEach-Object {
            $extName = if ($_.Name) { $_.Name } else { '(無副檔名)' }
            Write-Host ("    {0}：{1} 個" -f $extName, $_.Count)
        }
}

# 建立分類計畫（同名不覆寫：自動加 (1)、(2)…）
$plan = @()
foreach ($f in $files) {
    $ext = $f.Extension.ToLowerInvariant()
    $cat = '其他'
    foreach ($name in $Categories.Keys) {
        if ($Categories[$name] -contains $ext) { $cat = $name; break }
    }
    $destDir = Join-Path $Folder $cat
    $dest = Join-Path $destDir $f.Name
    $n = 1
    while ((Test-Path -LiteralPath $dest) -or ($plan.Destination -contains $dest)) {
        $dest = Join-Path $destDir ("{0} ({1}){2}" -f $f.BaseName, $n, $f.Extension)
        $n++
    }
    $plan += [PSCustomObject]@{
        Source      = $f.FullName
        Name        = $f.Name
        Category    = $cat
        Destination = $dest
    }
}

Write-Host "[步驟 3/4] 編號預覽清單（共 $($plan.Count) 個檔案，還沒有搬動任何檔案）："
for ($i = 0; $i -lt $plan.Count; $i++) {
    Write-Host ("    [{0}] {1}  ->  {2}\" -f ($i + 1), $plan[$i].Name, $plan[$i].Category)
}
foreach ($name in @($Categories.Keys) + '其他') {
    $count = @($plan | Where-Object { $_.Category -eq $name }).Count
    if ($count -gt 0) { Write-Host ("    小計 {0}：{1} 個" -f $name, $count) }
}

if ($plan.Count -eq 0) {
    Write-Host "沒有可以挑選的檔案，這個資料夾已經很乾淨了。"
    Read-Host '按 Enter 關閉視窗'
    exit 0
}

if ($Preview) {
    Write-Host "`n[預覽模式] 以上只是編號清單，沒有搬動任何檔案。"
    Write-Host "想真的挑選搬移，拿掉 -Preview 再執行一次（或右鍵直接執行）。"
    Read-Host '按 Enter 關閉視窗'
    exit 0
}

# 解析選擇：回傳選中的編號陣列；取消回傳空陣列；格式錯誤回傳 $null 請重輸
function Read-Selection {
    param([string]$Text, [int]$Total)
    $t = $Text.Trim()
    if ($t -eq '' -or $t -eq 'Q' -or $t -eq 'q') { return @() }
    if ($t -eq 'A' -or $t -eq 'a') { return @(1..$Total) }
    $picked = @()
    foreach ($part in ($t -split '[,，\s]+' | Where-Object { $_ -ne '' })) {
        if ($part -match '^(\d+)-(\d+)$') {
            $lo = [int]$Matches[1]; $hi = [int]$Matches[2]
            if ($lo -gt $hi) { $tmp = $lo; $lo = $hi; $hi = $tmp }
            if ($lo -lt 1 -or $hi -gt $Total) { return $null }
            $picked += $lo..$hi
        }
        elseif ($part -match '^\d+$') {
            $num = [int]$part
            if ($num -lt 1 -or $num -gt $Total) { return $null }
            $picked += $num
        }
        else { return $null }
    }
    if ($picked.Count -eq 0) { return $null }
    return @($picked | Sort-Object -Unique)
}

$selected = $null
while ($null -eq $selected) {
    $answer = Read-Host "`n[步驟 4/4] 輸入要搬的編號（多選 1,3,5／範圍 2-4／A 全選／Enter 或 Q 取消）"
    $selected = Read-Selection -Text $answer -Total $plan.Count
    if ($null -eq $selected) {
        Write-Host "看不懂這個輸入，或編號超出 1-$($plan.Count)。請再輸入一次（Enter 取消）。" -ForegroundColor Yellow
    }
}

if ($selected.Count -eq 0) {
    Write-Host "已取消，沒有搬動任何檔案。"
    Read-Host '按 Enter 關閉視窗'
    exit 0
}

$chosen = @($selected | ForEach-Object { $plan[$_ - 1] })
Write-Host "你選了 $($chosen.Count) 個（編號：$($selected -join ', ')），沒選的 $($plan.Count - $chosen.Count) 個留在原地。"

# 先建立 log，逐筆寫入「原路徑 -> 新路徑」，中途出錯也能照 log 復原
$logPath = Join-Path $Folder ("preview-select-sort-log-{0}.txt" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
@("# preview-select-sort 搬移紀錄 $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')",
  "# 復原方式：照下面每一行，把檔案從右邊路徑搬回左邊原路徑即可（本腳本不刪除檔案）") |
    Set-Content -LiteralPath $logPath -Encoding UTF8

$moved = 0
$failed = 0
$index = 0
foreach ($item in $chosen) {
    $index++
    $destDir = Split-Path $item.Destination -Parent
    try {
        if (-not (Test-Path -LiteralPath $destDir)) {
            New-Item -ItemType Directory -Path $destDir | Out-Null
        }
        Write-Host ("    [{0}/{1}] 搬移：{2} -> {3}\" -f $index, $chosen.Count, $item.Name, $item.Category)
        Move-Item -LiteralPath $item.Source -Destination $item.Destination -ErrorAction Stop
        Add-Content -LiteralPath $logPath -Encoding UTF8 -Value ("{0} -> {1}" -f $item.Source, $item.Destination)
        $moved++
    }
    catch {
        Write-Host ("    [{0}/{1}] 失敗（檔案留在原地）：{2} — {3}" -f $index, $chosen.Count, $item.Name, $_.Exception.Message) -ForegroundColor Red
        $failed++
    }
}

Write-Host "`n== 完成彙總 ==" -ForegroundColor Green
Write-Host "共搬移 $moved 個檔案，失敗 $failed 個，刪除 0 個，沒選留在原地 $($plan.Count - $chosen.Count) 個。"
Write-Host "搬移紀錄（可復原依據）：$logPath"
Read-Host '按 Enter 關閉視窗'
