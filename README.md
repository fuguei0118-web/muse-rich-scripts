# 桌面一鍵分類 desktop-sort.ps1（教學第 7 集配套）

把桌面檔案依副檔名分類到子資料夾。**先預覽、輸入 Y 才搬、不刪除、同名不覆寫、附 log 可復原。**

## 使用方式（Windows）

1. 下載 `desktop-sort.ps1`，放在桌面或任一資料夾。
2. 對檔案按右鍵 →「用 PowerShell 執行」。視窗會先列出分類清單，輸入 `Y` 才真的搬移，跑完會停住等你按 Enter，不會閃退。
3. 想先純預覽（完全不搬）：在該資料夾開 PowerShell，執行
   `powershell -ExecutionPolicy Bypass -File .\desktop-sort.ps1 -Preview`
4. 想整理別的資料夾：加 `-Folder "路徑"`，例如 `-Folder "$HOME\Downloads" -Preview`。

## 安全設計

- 預設只整理桌面；搬移前一定先顯示清單並等你輸入 Y。
- 不刪除任何檔案；同名檔案自動加編號，不覆寫。
- 每次搬移寫入 log，可依 log 復原。
- 腳本為 UTF-8 with BOM，Windows PowerShell 5.1 直接讀中文不亂碼。

---

# Sắp xếp màn hình một chạm desktop-sort.ps1 (kèm bài dạy tập 7)

Phân loại file trên màn hình theo đuôi file. **Xem trước trước, nhập Y mới di chuyển, không xóa, không ghi đè file trùng tên, có log để khôi phục.**

1. Tải `desktop-sort.ps1` về máy.
2. Nhấp chuột phải → "Run with PowerShell". Cửa sổ sẽ liệt kê danh sách trước, nhập `Y` mới di chuyển thật, chạy xong sẽ dừng chờ bạn nhấn Enter.
3. Chỉ xem trước: `powershell -ExecutionPolicy Bypass -File .\desktop-sort.ps1 -Preview`
