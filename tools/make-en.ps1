# Builds the English edition of the program from the Arabic source and the table app/lang/en.tsv.
# Only string literals change, so both editions run the same code. The build fails if any text has no translation.
param([string]$Root = (Split-Path $PSScriptRoot -Parent), [Parameter(Mandatory = $true)][string]$Out)
$ErrorActionPreference = 'Stop'
$utf8 = New-Object System.Text.UTF8Encoding($true)
$src = [IO.File]::ReadAllText("$Root/app/XQ55_ADB_Manager.ps1", $utf8).Replace("`r`n", "`n")
$map = New-Object 'System.Collections.Generic.Dictionary[string,string]' ([StringComparer]::Ordinal)
foreach ($l in [IO.File]::ReadAllText("$Root/app/lang/en.tsv", $utf8).Replace("`r`n", "`n").Split("`n")) {
  if (-not $l -or $l.StartsWith('#')) { continue }
  $c = $l.Split("`t")
  if ($c.Count -ne 2) { throw "Bad line in en.tsv: $l" }
  $map[$c[0].Replace([string][char]0x23CE, "`n")] = $c[1].Replace([string][char]0x23CE, "`n")
}
$tk = $null; $er = $null
$ast = [System.Management.Automation.Language.Parser]::ParseInput($src, [ref]$tk, [ref]$er)
if ($er.Count) { throw "Source has $($er.Count) syntax errors" }
$nodes = @($ast.FindAll({ param($x) ($x -is [System.Management.Automation.Language.StringConstantExpressionAst] -or $x -is [System.Management.Automation.Language.ExpandableStringExpressionAst]) -and $x.Extent.Text -match '[\u0600-\u06FF\u2190]' }, $true))
$missing = @($nodes | Where-Object { -not $map.ContainsKey($_.Extent.Text) } | ForEach-Object { "line $($_.Extent.StartLineNumber): $($_.Extent.Text)" })
if ($missing.Count) { throw ("No English text for:`n" + ($missing -join "`n")) }
$used = New-Object 'System.Collections.Generic.HashSet[string]'
$sb = New-Object System.Text.StringBuilder; $at = 0
foreach ($n in ($nodes | Sort-Object { $_.Extent.StartOffset })) {
  if ($n.Extent.StartOffset -lt $at) { throw "Nested text at line $($n.Extent.StartLineNumber)" }
  [void]$sb.Append($src, $at, $n.Extent.StartOffset - $at).Append($map[$n.Extent.Text])
  $at = $n.Extent.EndOffset; [void]$used.Add($n.Extent.Text)
}
[void]$sb.Append($src, $at, $src.Length - $at)
$en = $sb.ToString()
if (($en -split '(?m)^\$Rtl = \$true$').Count -ne 2) { throw 'The language line was not found once' }
$en = $en -replace '(?m)^\$Rtl = \$true$', '$Rtl = $false'
# the same variables must appear in both languages
function Get-Vars([string]$Text) {
  $a = [System.Management.Automation.Language.Parser]::ParseInput($Text, [ref]$null, [ref]$null)
  return (@($a.FindAll({ param($x) $x -is [System.Management.Automation.Language.VariableExpressionAst] -or $x -is [System.Management.Automation.Language.SubExpressionAst] }, $true) | ForEach-Object { $_.Extent.Text -replace '[{}]', '' } | Sort-Object) -join ' ')
}
foreach ($k in $map.Keys) { if ((Get-Vars $k) -cne (Get-Vars $map[$k])) { throw "Different variables: $k" } }
$ast2 = [System.Management.Automation.Language.Parser]::ParseInput($en, [ref]$tk, [ref]$er)
if ($er.Count) { throw "English edition has syntax errors: $($er[0].Message) line $($er[0].Extent.StartLineNumber)" }
[IO.File]::WriteAllText($Out, $en, $utf8)
foreach ($k in $map.Keys) { if (-not $used.Contains($k)) { Write-Host "unused text: $k" } }
"English edition: $($nodes.Count) texts, $($map.Count) entries"
