<#
  Actualiza la seccion TRIBUNA de list1 y list2 con las senales de https://tribuna.lol

  Uso:
    .\update-tribuna.ps1              # anade/actualiza todas las senales conocidas
    .\update-tribuna.ps1 -OnlyLive    # solo las que responden ahora mismo (HTTP 200)
    .\update-tribuna.ps1 -DryRun      # muestra el resultado sin escribir los ficheros

  - Lee https://tribuna.lol/api/programming/home y /api/iptv/channels para sacar los ids.
  - Conserva los ids que ya estaban en la seccion (no se pierden si la API deja de listarlos).
  - Cada senal: https://files.tribuna.lol/<id>/index.m3u8 (igual en list1 y list2).
  - Las senales solo emiten cerca de su evento; el resto devuelve 404 hasta entonces.
#>
param(
  [switch]$OnlyLive,
  [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
$base   = 'https://tribuna.lol'
$files  = 'https://files.tribuna.lol'
$logo   = "$base/tribuna-logo.png"
$lists  = @('list1', 'list2') | ForEach-Object { Join-Path $PSScriptRoot $_ }
$header = @'
############################################################
# TRIBUNA (tribuna.lol)
############################################################
'@
$marker = '# TRIBUNA (tribuna.lol)'

function Get-Json($path) {
  try { Invoke-RestMethod -Uri "$base$path" -UserAgent 'Mozilla/5.0' -TimeoutSec 30 }
  catch { Write-Warning "No se pudo leer $path : $($_.Exception.Message)"; $null }
}

function Get-Pretty($id) {
  switch -Regex ($id) {
    '^mplus$'                  { return 'Movistar Plus+' }
    '^vamos(\d*)$'             { return ('M+ Vamos ' + $Matches[1]).Trim() }
    '^movistar-liga(?:-(\d+))?$'      { return ('M+ Liga ' + $Matches[1]).Trim() }
    '^movistar-champions(?:-(\d+))?$' { return ('M+ Champions ' + $Matches[1]).Trim() }
    '^hypermotion(?:-(\d+))?$' { return ('Hypermotion ' + $Matches[1]).Trim() }
    '^mdeportes(\d*)$'         { return ('M+ Deportes ' + $Matches[1]).Trim() }
    '^dazn-?(\d+)(?:-(\d+))?$' { $n = "DAZN $($Matches[1])"; if ($Matches[2]) { $n += " alt $($Matches[2])" }; return $n }
    '^dazn[12]m$'              { return 'DAZN ' + $id.Substring(4,1) + ' M' }
    '^eurosport(\d)$'          { return 'Eurosport ' + $Matches[1] }
    '^la1$'                    { return 'LA1' }
    '^iptv-a1-2$'              { return 'DAZN F1 (iptv)' }
    default {
      $t = ($id -replace '[-_]+', ' ')
      return (Get-Culture).TextInfo.ToTitleCase($t)
    }
  }
}

# --- 1. Recoger ids ----------------------------------------------------------
$ids = [System.Collections.Generic.List[string]]::new()
function Add-Id($v) { if ($v -and -not $ids.Contains($v)) { $ids.Add($v) } }

$homeData = Get-Json '/api/programming/home'
if ($homeData) {
  foreach ($f in $homeData.fixtures) {
    foreach ($s in @($f.signalIds))          { Add-Id $s }
    foreach ($s in @($f.candidateSignalIds)) { Add-Id $s }
  }
  foreach ($s in @($homeData.hiddenSignalIds)) { Add-Id $s }
}
$iptv = Get-Json '/api/iptv/channels'
if ($iptv) { foreach ($c in @($iptv.channels)) { Add-Id $c.id } }

# Conservar los que ya estaban en la lista
$list1 = $lists[0]
$raw = [IO.File]::ReadAllText($list1, [Text.UTF8Encoding]::new($false))
foreach ($m in [regex]::Matches($raw, [regex]::Escape($files) + '/([^/\s]+)/index\.m3u8')) { Add-Id $m.Groups[1].Value }

if ($ids.Count -eq 0) { throw 'No se encontro ninguna senal.' }

# --- 2. Probar cuales responden ---------------------------------------------
$entries = foreach ($id in ($ids | Sort-Object)) {
  $url = "$files/$id/index.m3u8"
  try {
    $r = Invoke-WebRequest -Uri $url -Method Head -UserAgent 'Mozilla/5.0' -TimeoutSec 15 -UseBasicParsing
    $live = ($r.StatusCode -eq 200)
  } catch { $live = $false }
  [pscustomobject]@{ Id = $id; Url = $url; Live = $live; Name = Get-Pretty $id }
}
$live = @($entries | Where-Object Live).Count
Write-Host "Senales: $($entries.Count) | activas ahora: $live"
$entries | ForEach-Object { '{0,-6} {1,-26} {2}' -f ($(if ($_.Live) { 'LIVE' } else { '-' })), $_.Id, $_.Name } | Write-Host
if ($OnlyLive) { $entries = @($entries | Where-Object Live) }

# --- 3. Construir seccion -----------------------------------------------------
$sb = [System.Text.StringBuilder]::new()
[void]$sb.Append($header + "`n`n")
foreach ($e in $entries) {
  [void]$sb.Append("#EXTINF:-1 tvg-logo=`"$logo`" group-title=`"Tribuna`" tvg-id=`"`",$($e.Name)`n")
  [void]$sb.Append($e.Url + "`n`n")
}
$section = $sb.ToString()

# --- 4. Escribir en list1 y list2 ---------------------------------------------
foreach ($path in $lists) {
  $text = [IO.File]::ReadAllText($path, [Text.UTF8Encoding]::new($false))
  $crlf = $text.Contains("`r`n")
  $text = $text -replace "`r`n", "`n"

  $idx = $text.IndexOf($marker)
  if ($idx -ge 0) {
    # la seccion va al final: quitar desde la linea de '####' anterior al marcador
    $start = $text.LastIndexOf("############################################################", $idx)
    $text = $text.Substring(0, $start).TrimEnd("`n") + "`n`n"
  } else {
    $text = $text.TrimEnd("`n") + "`n`n"
  }
  $text += $section.TrimEnd("`n") + "`n"
  if ($crlf) { $text = $text -replace "`n", "`r`n" }

  if ($DryRun) { Write-Host "[DryRun] $path -> $($entries.Count) canales Tribuna" }
  else {
    [IO.File]::WriteAllText($path, $text, [Text.UTF8Encoding]::new($false))
    Write-Host "Actualizado $path ($($entries.Count) canales Tribuna)"
  }
}
