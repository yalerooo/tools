<#
  Actualiza la seccion TRIBUNA de list1 y list2 con las senales de https://tribuna.lol

  Uso:
    .\update-tribuna.ps1              # anade/actualiza todas las senales conocidas
    .\update-tribuna.ps1 -OnlyLive    # solo las que responden ahora mismo (HTTP 200)
    .\update-tribuna.ps1 -DryRun      # muestra el resultado sin escribir los ficheros

  - Lee la tabla de canales del bundle JS de tribuna.lol (id de guia -> id de stream real) y /api/iptv/channels.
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

function Get-Text($url) { (Invoke-WebRequest -Uri $url -UserAgent 'Mozilla/5.0' -TimeoutSec 60 -UseBasicParsing).Content }

# --- 1. Leer la tabla de canales de la propia web ------------------------------
# El id de la guia (p.ej. movistar-liga-3) NO es el id del stream (mliga3): la
# relacion esta en el bundle JS de la web: {id:'..',name:'..',...,sourceUrl:$('<streamId>')}
$indexHtml = Get-Text $base
$bundlePath = [regex]::Match($indexHtml, '/assets/index-[^"''s]+.js').Value
if (-not $bundlePath) { throw 'No se encontro el bundle JS de tribuna.lol.' }
$bundle = Get-Text ($base + $bundlePath)
$rx = '\{id:`([^`]+)`,name:`([^`]+)`[^{}]*?sourceUrl:\$\(`([^`]+)`\)'
$table = [System.Collections.Generic.List[object]]::new()
foreach ($m in [regex]::Matches($bundle, $rx)) {
  $table.Add([pscustomobject]@{ GuideId = $m.Groups[1].Value; Name = $m.Groups[2].Value; StreamId = $m.Groups[3].Value })
}
# Canales IPTV extra que anuncia la API (el id del stream es el propio id)
$iptv = Get-Json '/api/iptv/channels'
if ($iptv) {
  foreach ($c in @($iptv.channels)) {
    if (-not ($table | Where-Object StreamId -eq $c.id)) { $table.Add([pscustomobject]@{ GuideId = $c.id; Name = $c.name; StreamId = $c.id }) }
  }
}
if ($table.Count -eq 0) { throw 'No se pudo leer la tabla de canales (cambio el bundle de la web?).' }

# --- 2. Probar cuales responden ---------------------------------------------
$entries = foreach ($t in $table) {
  $url = "$files/$($t.StreamId)/index.m3u8"
  try {
    $r = Invoke-WebRequest -Uri $url -Method Head -UserAgent 'Mozilla/5.0' -TimeoutSec 15 -UseBasicParsing
    $isLive = ($r.StatusCode -eq 200)
  } catch { $isLive = $false }
  [pscustomobject]@{ Id = $t.StreamId; Url = $url; Live = $isLive; Name = $t.Name }
}
$live = @($entries | Where-Object Live).Count
Write-Host "Senales: $(@($entries).Count) | activas ahora: $live"
$entries | ForEach-Object { '{0,-6} {1,-22} {2}' -f $(if ($_.Live) { 'LIVE' } else { '-' }), $_.Id, $_.Name } | Write-Host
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
