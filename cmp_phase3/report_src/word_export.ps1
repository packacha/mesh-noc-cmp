param([string]$Html, [string]$Docx, [string]$Pdf)
# Open the HTML in Word, landscape Letter, put the pictures into the file,
# save as .docx, then export the .docx to PDF.
$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
try {
    $doc = $word.Documents.Open($Html, $false, $true)
    $word.ActiveWindow.View.Type = 3
    $doc.PageSetup.Orientation = 1
    $doc.PageSetup.TopMargin = 40; $doc.PageSetup.BottomMargin = 40
    $doc.PageSetup.LeftMargin = 40; $doc.PageSetup.RightMargin = 40
    foreach ($s in @($doc.InlineShapes)) {
        if ($s.LinkFormat -ne $null) {
            $s.LinkFormat.SavePictureWithDocument = $true
            $s.LinkFormat.BreakLink()
        }
    }
    $w = $doc.PageSetup.PageWidth - $doc.PageSetup.LeftMargin - $doc.PageSetup.RightMargin
    foreach ($s in @($doc.InlineShapes)) {
        $s.LockAspectRatio = -1
        if ($s.Width -gt $w) { $s.Width = $w }
    }
    foreach ($t in @($doc.Tables)) { $t.AutoFitBehavior(1); $t.AutoFitBehavior(2) }
    $doc.SaveAs2($Docx, 16)
    $doc.Close($false)
    $doc = $word.Documents.Open($Docx, $false, $true)
    $doc.ExportAsFixedFormat($Pdf, 17)
    $doc.Close($false)
    "ok"
} finally {
    $word.Quit()
}
