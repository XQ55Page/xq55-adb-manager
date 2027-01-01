# XQ55 ADB Manager
# نافذة البرنامج الرئيسية، في ملف مستقل لأن PowerShell يحتاج إلى تحميل WinForms قبل قراءة الصنف
# إذا كانت النافذة ممررة فالنقر لا يحركها، وإلا وقع رفع زر الفأرة على صف آخر. أما التنقل بلوحة المفاتيح فيُظهر العنصر كاملا
# Copyright (c) 2026 Abdulrahman Alenezi (XQ55), XQ55.com. All rights reserved.
class XqForm : System.Windows.Forms.Form {
  [System.Drawing.Point] ScrollToControl([System.Windows.Forms.Control]$c) {
    $d = $this.DisplayRectangle
    if ([System.Windows.Forms.Control]::MouseButtons -ne [System.Windows.Forms.MouseButtons]::None) { return $d.Location }
    $r = $this.RectangleToClient($c.Parent.RectangleToScreen($c.Bounds))
    $y = $d.Y; $h = $this.ClientSize.Height
    if ($r.Top -lt 0) { $y -= $r.Top } elseif ($r.Bottom -gt $h) { $y -= [math]::Min($r.Bottom - $h, $r.Top) }
    return [System.Drawing.Point]::new($d.X, $y)
  }
}
[XqForm]::new()
