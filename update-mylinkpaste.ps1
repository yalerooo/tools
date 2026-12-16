<#
  Anade a list1 y list2 los enlaces Acestream de un codigo MyLinkPaste (app LinkNova)

  Uso:
    .\update-mylinkpaste.ps1                      # codigo por defecto (lista de TOKYOGHOULL)
    .\update-mylinkpaste.ps1 -Code <codigo>       # otro codigo MyLinkPaste
    .\update-mylinkpaste.ps1 -DryRun              # muestra el resultado sin escribir los ficheros

  - Lee el JSON publico del servidor por defecto de LinkNova: https://test.bytokyo.dpdns.org/<codigo>
  - Las categorias ("type":"category","ref":"<codigo>") apuntan a otras listas: se resuelven recursivamente.
  - Solo se anaden ids que aun no estan en la lista, como "alt" del canal equivalente (mismo logo,
    grupo y tvg-id). Los canales que no existen en la lista se informan y se colocan a mano.
#>
param(
  [string]$Code = '681fc74c1833d17ffd9a9c59',
  [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
$base  = 'https://test.bytokyo.dpdns.org'
$lists = @{ 'list1' = '127.0.0.1'; 'list2' = '192.168.68.110' }

# --- 1. Leer el codigo y sus referencias --------------------------------------
# Se usa curl.exe: el servidor responde 403 a otros clientes (p.ej. Python urllib).
function Get-Code($c) {
  $tmp = [IO.Path]::GetTempFileName()
  try {
    & curl.exe -s --fail -o $tmp "$base/$c"
    if ($LASTEXITCODE -ne 0) { throw "curl fallo ($LASTEXITCODE) leyendo $base/$c" }
    [IO.File]::ReadAllText($tmp, [Text.UTF8Encoding]::new($false)) | ConvertFrom-Json
  } finally { Remove-Item $tmp -ErrorAction SilentlyContinue }
}

$seen  = @{}
$links = [System.Collections.Generic.List[object]]::new()
function Read-Items($items, $depth) {
  foreach ($it in @($items)) {
    if ($it.url -match 'acestream://([0-9a-f]{40})') { $links.Add([pscustomobject]@{ Name = "$($it.name)".Trim(); Id = $Matches[1] }) }
    if ($it.subLinks) { Read-Items $it.subLinks $depth }
    if ($it.ref -and -not $seen.ContainsKey($it.ref) -and $depth -lt 6) {
      $seen[$it.ref] = $true
      Start-Sleep -Milliseconds 300
      Read-Items (Get-Code $it.ref) ($depth + 1)
    }
  }
}
$seen[$Code] = $true
Read-Items (Get-Code $Code) 0
$uniq  = @{}
$links = @($links | Where-Object { -not $uniq.ContainsKey($_.Id) -and ($uniq[$_.Id] = $true) })
Write-Host "Codigo $Code -> $($seen.Count) listas, $($links.Count) enlaces Acestream"

# --- 2. Nombres del codigo -> nombres de la lista -----------------------------
# Los '*' / '**' del final son decoracion (servidor 1 / 2): se quitan y pasan a ser "alt".
$names = [ordered]@{
  '^DAZN Baloncesto (\d+p)$'   = 'DAZN Baloncesto 1 $1'
  '^DAZN LaLiga'               = 'DAZN Liga'
  '^DAZN MotoGP'               = 'Dazn MotoGP'
  '^DAZN (\d) '                = 'Dazn $1 '
  '^Eurosport 1 '              = 'Eurosport '
  '^M\+ LaLiga'                = 'M. Liga'
  '^M\+ Liga de Campeones'     = 'CAMPEONES'
  '^M\+ Deportes (\d+p)$'      = 'Deportes 1 $1'
  '^M\+ Deportes '             = 'Deportes '
  '^M\+ Vamos'                 = '#VAMOS'
  '^M\+ Golf'                  = 'Movistar + Golf'
  '^M\+ (PLUS )?(\d+p)$'       = 'Movistar Plus+ $2'
  '^Hypermotion'               = 'HYPERMOTION'
  '^Esport3 '                  = 'ESPORTS 3 '
  '^Real Madrid TV '           = 'REAL MADRID TV '
  '^Teledeporte '              = 'TELEDEPORTE '
}
function Convert-Name($n) {
  $n = ($n -replace '\s*\*+$', '').Trim()
  foreach ($k in $names.Keys) { if ($n -match $k) { $n = $n -replace $k, $names[$k]; break } }
  if ($n -notmatch '\d+p$|4k$') { $n += ' 1080p' }
  $n
}

# --- 3. Anadir en list1 y list2 -----------------------------------------------
$sample = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'list1'), [Text.UTF8Encoding]::new($false))
$have   = [regex]::Matches($sample, 'id=([0-9a-f]{40})') | ForEach-Object { $_.Groups[1].Value }
$todo   = @($links | Where-Object { $have -notcontains $_.Id } | ForEach-Object { [pscustomobject]@{ Name = Convert-Name $_.Name; Id = $_.Id } })
Write-Host "Ya en la lista: $($links.Count - $todo.Count) | nuevos: $($todo.Count)"

foreach ($file in $lists.Keys) {
  $path  = Join-Path $PSScriptRoot $file
  $text  = [IO.File]::ReadAllText($path, [Text.UTF8Encoding]::new($false))
  $crlf  = $text.Contains("`r`n")
  $lines = [System.Collections.Generic.List[string]]::new([string[]]($text -replace "`r`n", "`n").Split("`n"))
  $added = 0; $missing = @()

  foreach ($t in $todo) {
    # ultimo canal de la lista con el mismo nombre base (sin " alt N")
    $last = -1; $count = 0
    for ($i = 0; $i -lt $lines.Count; $i++) {
      if ($lines[$i] -match '^#EXTINF.*",(.*)$' -and ($Matches[1] -replace ' alt \d+$', '') -ceq $t.Name) { $last = $i; $count++ }
    }
    if ($last -lt 0) { $missing += $t; continue }
    $attrs = $lines[$last].Substring(0, $lines[$last].LastIndexOf('",') + 1)
    $lines.InsertRange($last + 2, [string[]]@("$attrs,$($t.Name) alt $($count + 1)", "http://$($lists[$file]):6878/ace/getstream?id=$($t.Id)"))
    $added++
  }

  if ($file -eq 'list1') {
    $todo | Where-Object { $missing -notcontains $_ } | ForEach-Object { Write-Host "  + $($_.Name)  $($_.Id)" }
    $missing | ForEach-Object { Write-Warning "Canal nuevo, no existe en la lista (colocar a mano): $($_.Name)  $($_.Id)" }
  }

  $out = $lines -join "`n"
  if ($crlf) { $out = $out -replace "`n", "`r`n" }
  if ($DryRun) { Write-Host "[DryRun] $path -> $added enlaces nuevos" }
  else {
    [IO.File]::WriteAllText($path, $out, [Text.UTF8Encoding]::new($false))
    Write-Host "Actualizado $path ($added enlaces nuevos)"
  }
}
