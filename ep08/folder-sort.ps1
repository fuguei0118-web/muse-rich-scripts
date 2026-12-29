<#
  folder-sort.ps1 — 下載資料夾依副檔名分類（教學第 8 集）
  鐵則：先預覽、輸入 Y 才搬、不刪除、同名不覆寫、寫 log 可復原。

  最簡單用法（右鍵「用 PowerShell 執行」，不用打任何參數）：
    1) 先列出預覽清單（預設整理你的「下載」資料夾）；
    2) 看清楚後輸入 Y 才真的搬移，其他任意鍵取消；
    3) 過程逐步顯示，結尾顯示彙總並停住，按 Enter 才關閉視窗。

  進階用法（在 PowerShell 裡，先切到本檔案所在資料夾）：
    1) 只預覽，不搬任何檔案：
         .\folder-sort.ps1 -Preview
    2) 指定要整理的資料夾：
         .\folder-sort.ps1 -Folder "$HOME\Downloads"
         .\folder-sort.ps1 -Folder "D:\我的檔案" -Preview

  若出現「因為這個系統上已停用指令碼執行」（ExecutionPolicy 執行原則）：
    不要把執行原則改成 Unrestricted（那等於把門全拆了）。
    只對這一次執行放行即可（Bypass 單次用法，關掉視窗就失效）：
         powershell -ExecutionPolicy Bypass -File .\folder-sort.ps1
    或只允許本機腳本（目前使用者範圍 CurrentUser）：
         Set-ExecutionPolicy -Scope CurrentUser RemoteSigned
    執行完想改回來：
         Set-ExecutionPolicy -Scope CurrentUser Restricted

  復原：每次真的執行都會在目標資料夾產生 folder-sort-log-時間.txt，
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

Write-Host "== folder-sort：下載資料夾分類（教學第 8 集）==" -ForegroundColor Cyan
Write-Host "[步驟 1/4] 掃描資料夾：$Folder"

if (-not (Test-Path -LiteralPath $Folder)) {
    Write-Host "找不到資料夾：$Folder" -ForegroundColor Red
    Write-Host "請確認路徑，或用 -Folder 指定要整理的資料夾。"
    Read-Host '按 Enter 關閉視窗'
    exit 1
}

# 只看目標資料夾第一層的檔案：不碰子資料夾、不碰捷徑(.lnk)、
# 不碰本腳本本身、也不碰以前的搬移紀錄 log
$files = @(Get-ChildItem -LiteralPath $Folder -File |
    Where-Object {
        $_.Extension -ne '.lnk' -and
        $_.FullName -ne $PSCommandPath -and
        $_.Name -notlike 'folder-sort-log-*.txt'
    })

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

Write-Host "[步驟 3/4] 分類預覽清單（共 $($plan.Count) 個檔案）："
foreach ($item in $plan) {
    Write-Host ("    {0}  ->  {1}\" -f $item.Name, $item.Category)
}
foreach ($name in @($Categories.Keys) + '其他') {
    $count = @($plan | Where-Object { $_.Category -eq $name }).Count
    if ($count -gt 0) { Write-Host ("    小計 {0}：{1} 個" -f $name, $count) }
}

if ($plan.Count -eq 0) {
    Write-Host "沒有需要分類的檔案，這個資料夾已經很乾淨了。"
    Read-Host '按 Enter 關閉視窗'
    exit 0
}

if ($Preview) {
    Write-Host "`n[預覽模式] 以上只是清單，沒有搬動任何檔案。"
    Write-Host "確認沒問題後，拿掉 -Preview 再執行一次（或右鍵直接執行）。"
    Read-Host '按 Enter 關閉視窗'
    exit 0
}

$answer = Read-Host "`n[步驟 4/4] 確認要照上面清單搬移嗎？輸入 Y 才執行，其他任意鍵取消"
if ($answer -ne 'Y') {
    Write-Host "已取消，沒有搬動任何檔案。"
    Read-Host '按 Enter 關閉視窗'
    exit 0
}

# 先建立 log，逐筆寫入「原路徑 -> 新路徑」，中途出錯也能照 log 復原
$logPath = Join-Path $Folder ("folder-sort-log-{0}.txt" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
@("# folder-sort 搬移紀錄 $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')",
  "# 復原方式：照下面每一行，把檔案從右邊路徑搬回左邊原路徑即可（本腳本不刪除檔案）") |
    Set-Content -LiteralPath $logPath -Encoding UTF8

$moved = 0
$failed = 0
$index = 0
foreach ($item in $plan) {
    $index++
    $destDir = Split-Path $item.Destination -Parent
    try {
        if (-not (Test-Path -LiteralPath $destDir)) {
            New-Item -ItemType Directory -Path $destDir | Out-Null
        }
        Write-Host ("    [{0}/{1}] 搬移：{2} -> {3}\" -f $index, $plan.Count, $item.Name, $item.Category)
        Move-Item -LiteralPath $item.Source -Destination $item.Destination -ErrorAction Stop
        Add-Content -LiteralPath $logPath -Encoding UTF8 -Value ("{0} -> {1}" -f $item.Source, $item.Destination)
        $moved++
    }
    catch {
        Write-Host ("    [{0}/{1}] 失敗（檔案留在原地）：{2} — {3}" -f $index, $plan.Count, $item.Name, $_.Exception.Message) -ForegroundColor Red
        $failed++
    }
}

Write-Host "`n== 完成彙總 ==" -ForegroundColor Green
Write-Host "共搬移 $moved 個檔案，失敗 $failed 個，刪除 0 個。"
Write-Host "搬移紀錄（可復原依據）：$logPath"
Read-Host '按 Enter 關閉視窗'
