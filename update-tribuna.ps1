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
  $nm = $m.Groups[2].Value
  if ($nm.Contains([string][char]0x00C3)) { $nm = [Text.Encoding]::UTF8.GetString([Text.Encoding]::GetEncoding(28591).GetBytes($nm)) }
  $table.Add([pscustomobject]@{ GuideId = $m.Groups[1].Value; Name = $nm; StreamId = $m.Groups[3].Value })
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

# Logos por senal: se reutilizan los de los canales equivalentes de la lista (mismo patron que el resto).
$logos = @{
  'Dazn 1' = 'https://upload.wikimedia.org/wikipedia/commons/0/06/DAZN_Logo_Master.svg'
  'DAZN F1' = 'https://upload.wikimedia.org/wikipedia/commons/7/70/DAZN_F1_logo.png'
  'DAZN Liga' = 'https://upload.wikimedia.org/wikipedia/commons/thumb/e/e6/DAZN_LaLiga_logo.svg/1280px-DAZN_LaLiga_logo.svg.png'
  'Dazn MotoGP' = 'https://www.motociclismo.es/uploads/s1/13/79/68/14/motogp-logo-white.jpeg'
  'Eurosport' = 'https://s3-eu-west-1.amazonaws.com/tpd/logos/4d453e6300006400050e83f7/0x0.png'
  'HYPERMOTION' = 'https://thumb.wikimedia.org/wikipedia/commons/thumb/d/d9/LaLiga_Hypermotion_2023_Vertical_Logo.svg/1280px-LaLiga_Hypermotion_2023_Vertical_Logo.svg.png'
  'LA1' = 'https://upload.wikimedia.org/wikipedia/commons/1/1b/Logo_La_1.svg'
  'Deportes 1' = 'https://upload.wikimedia.org/wikipedia/commons/thumb/d/db/Deportes_por_Movistar_Plus%2B_2023_Logo.svg/1280px-Deportes_por_Movistar_Plus%2B_2023_Logo.svg.png'
  'CAMPEONES' = 'https://upload.wikimedia.org/wikipedia/commons/thumb/4/43/Liga_de_Campeones_por_Movistar_Plus%2B_2022_logo.svg/3840px-Liga_de_Campeones_por_Movistar_Plus%2B_2022_logo.svg.png'
  'CAMPEONES 2' = 'https://r2.thesportsdb.com/images/media/channel/logo/mngo1u1726843207.png'
  'CAMPEONES 3' = 'https://r2.thesportsdb.com/images/media/channel/logo/iqnje61766488078.png'
  'CAMPEONES 4' = 'https://r2.thesportsdb.com/images/media/channel/logo/s4w9nw1726843104.png'
  'CAMPEONES 5' = 'https://r2.thesportsdb.com/images/media/channel/logo/mu3u8x1765200004.png'
  'CAMPEONES 6' = 'https://r2.thesportsdb.com/images/media/channel/logo/efl5he1765200230.png'
  'CAMPEONES 7' = 'https://raw.githubusercontent.com/yalerooo/tools/main/logos/campeones-7-unused.png'
  'CAMPEONES 8' = 'https://raw.githubusercontent.com/yalerooo/tools/main/logos/campeones-8-unused.png'
  'M. Liga' = 'https://r2.thesportsdb.com/images/media/channel/logo/23v0bw1692438187.png'
  'M. Liga 2' = 'https://r2.thesportsdb.com/images/media/channel/logo/y8bezh1692969735.png'
  'M. Liga 3' = 'https://r2.thesportsdb.com/images/media/channel/logo/dri1zn1764701454.png'
  'M. Liga 4' = 'https://r2.thesportsdb.com/images/media/channel/logo/swyxcc1764701305.png'
  'Movistar Plus+' = 'https://play-lh.googleusercontent.com/X2Y3Zu_OCCzfHTXFXYnY6DMbYvnInOEyVpyNKuhNojeXGrvmvi7jnX4Cj0N_lzB0MH8psLga2p7bN8he4GrwlQ'
  '#VAMOS' = 'https://upload.wikimedia.org/wikipedia/commons/thumb/c/cb/Vamos_por_Movistar_Plus%2B_2023_Logo.svg/1280px-Vamos_por_Movistar_Plus%2B_2023_Logo.svg.png'
  'M+ Baloncesto 2' = 'https://pbs.twimg.com/profile_images/1483727762904989698/VkwAG6mm_400x400.png'
  'RALLY TV' = 'https://raw.githubusercontent.com/yalerooo/tools/main/logos/rally-tv.jpg'
  'Primera Federacion' = 'https://raw.githubusercontent.com/yalerooo/tools/main/logos/primera-federacion.png'
}
function Get-Logo($name) {
  switch -Regex ($name) {
    '^M Champions(?: (\d+))?$' { $k = if ($Matches[1]) { [int]$Matches[1] } else { 1 }
                                 if ($k -ge 2 -and $k -le 8) { return $logos["CAMPEONES $k"] }
                                 return $logos['CAMPEONES'] }
    '^M Liga(?: (\d+))?$'      { if ($Matches[1] -and $logos.ContainsKey("M. Liga $($Matches[1])")) { return $logos["M. Liga $($Matches[1])"] }; return $logos['M. Liga'] }
    '^Movistar Liga$'          { return $logos['M. Liga'] }
    '^DAZN Liga'               { return $logos['DAZN Liga'] }
    '^DAZN MotoGP$'            { return $logos['Dazn MotoGP'] }
    'f1'                       { return $logos['DAZN F1'] }
    '^Rally TV$'               { return $logos['RALLY TV'] }
    '^Primera Federaci'        { return $logos['Primera Federacion'] }
    '^M\+ Deportes'            { return $logos['Deportes 1'] }
    '^M\+ Baloncesto'          { return $logos['M+ Baloncesto 2'] }
    '^(M\+ )?Vamos'            { return $logos['#VAMOS'] }
    '^Mplus$'                  { return $logos['Movistar Plus+'] }
    '^HyperMotion'             { return $logos['HYPERMOTION'] }
    '^Eurosport'               { return $logos['Eurosport'] }
    '^La 1$'                   { return $logos['LA1'] }
    '^(DAZN \d|Red Bull TV|Unbeaten)' { return $logos['Dazn 1'] }
    default                    { return $logo }
  }
}

# --- 3. Construir seccion -----------------------------------------------------
$sb = [System.Text.StringBuilder]::new()
[void]$sb.Append($header + "`n`n")
foreach ($e in $entries) {
  [void]$sb.Append("#EXTINF:-1 tvg-logo=`"$(Get-Logo $e.Name)`" group-title=`"Tribuna`" tvg-id=`"`",$($e.Name)`n")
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
