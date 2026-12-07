param(
  [int]$Port = 8000
)

$root = [System.IO.Path]::GetFullPath($PSScriptRoot)
$dataDir = Join-Path $root 'data'
$dbPath = Join-Path $dataDir 'database.json'

if (-not (Test-Path -LiteralPath $dataDir)) {
  New-Item -ItemType Directory -Path $dataDir -Force | Out-Null
}
if (-not (Test-Path -LiteralPath $dbPath)) {
  '{"bookings":[],"contacts":[]}' | Set-Content -LiteralPath $dbPath -Encoding UTF8
}

function Read-Database {
  $raw = Get-Content -LiteralPath $dbPath -Raw -Encoding UTF8
  $obj = $raw | ConvertFrom-Json
  $bookings = New-Object System.Collections.ArrayList
  if ($obj.bookings) {
    foreach ($b in $obj.bookings) { [void]$bookings.Add($b) }
  }
  $contacts = New-Object System.Collections.ArrayList
  if ($obj.contacts) {
    foreach ($c in $obj.contacts) { [void]$contacts.Add($c) }
  }
  return @{ bookings = $bookings; contacts = $contacts }
}

function Save-Database($db) {
  $payload = [ordered]@{
    bookings = @($db.bookings.ToArray())
    contacts = @($db.contacts.ToArray())
  }
  $json = $payload | ConvertTo-Json -Depth 6
  [System.IO.File]::WriteAllText($dbPath, $json, [System.Text.UTF8Encoding]::new($false))
}

function Send-Json($res, [int]$statusCode, $obj) {
  $res.StatusCode = $statusCode
  $res.ContentType = 'application/json; charset=utf-8'
  $res.Headers.Add('Cache-Control', 'no-store')
  $json = $obj | ConvertTo-Json -Depth 6
  $bytes = [System.Text.Encoding]::UTF8.GetBytes($json)
  $res.ContentLength64 = $bytes.Length
  $res.OutputStream.Write($bytes, 0, $bytes.Length)
  $res.OutputStream.Close()
}

function Read-RequestBody($req) {
  $reader = New-Object System.IO.StreamReader($req.InputStream, $req.ContentEncoding)
  $body = $reader.ReadToEnd()
  $reader.Close()
  return $body
}

$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add("http://localhost:$Port/")
$listener.Start()
Write-Host "SERVING http://localhost:$Port/ FROM $root (API + Database ready)"

while ($listener.IsListening) {
  $ctx = $null
  try {
    $ctx = $listener.GetContext()
  } catch {
    break
  }

  try {
    $req = $ctx.Request
    $res = $ctx.Response
    $path = $req.Url.AbsolutePath
    $method = $req.HttpMethod.ToUpperInvariant()

    if ($path -eq '/api/bookings') {
      if ($method -eq 'GET') {
        $db = Read-Database
        $num = $req.QueryString['num']
        if ($num) {
          $match = $db.bookings | Where-Object { $_.bookingNumber -eq $num } | Select-Object -First 1
          if ($match) {
            Send-Json $res 200 $match
          } else {
            Send-Json $res 404 @{ error = 'Booking not found' }
          }
        } else {
          Send-Json $res 200 @{ bookings = @($db.bookings.ToArray()) }
        }
        continue
      }

      if ($method -eq 'POST') {
        $raw = Read-RequestBody $req
        $inputData = $raw | ConvertFrom-Json
        $db = Read-Database
        $existingNums = @($db.bookings | ForEach-Object { $_.bookingNumber })
        do {
          $num = [string](Get-Random -Minimum 1000 -Maximum 10000)
        } while ($existingNums -contains $num)

        $entry = [ordered]@{
          bookingNumber = $num
          date          = [string]$inputData.date
          time          = [string]$inputData.time
          goal          = [string]$inputData.goal
          notes         = if ($inputData.notes) { [string]$inputData.notes } else { '' }
          createdAt     = (Get-Date).ToUniversalTime().ToString('o')
        }
        [void]$db.bookings.Add([pscustomobject]$entry)
        Save-Database $db
        Send-Json $res 201 $entry
        continue
      }
    }

    if ($path -eq '/api/contacts') {
      if ($method -eq 'GET') {
        $db = Read-Database
        Send-Json $res 200 @{ contacts = @($db.contacts.ToArray()) }
        continue
      }

      if ($method -eq 'POST') {
        $raw = Read-RequestBody $req
        $inputData = $raw | ConvertFrom-Json
        $db = Read-Database
        $entry = [ordered]@{
          id        = ($db.contacts.Count + 1)
          name      = [string]$inputData.name
          phone     = [string]$inputData.phone
          service   = [string]$inputData.service
          message   = if ($inputData.message) { [string]$inputData.message } else { '' }
          createdAt = (Get-Date).ToUniversalTime().ToString('o')
        }
        [void]$db.contacts.Add([pscustomobject]$entry)
        Save-Database $db
        Send-Json $res 201 $entry
        continue
      }
    }

    if ($path -eq '/download') {
      $zipPath = [System.IO.Path]::GetFullPath((Join-Path (Split-Path $root -Parent) 'dancerportfolio.zip'))
      if (-not (Test-Path -LiteralPath $zipPath -PathType Leaf)) {
        $res.StatusCode = 404
        $res.Close()
        continue
      }
      $bytes = [System.IO.File]::ReadAllBytes($zipPath)
      $res.StatusCode = 200
      $res.ContentType = 'application/zip'
      $res.Headers.Add('Content-Disposition', 'attachment; filename="dancerportfolio.zip"')
      $res.ContentLength64 = $bytes.Length
      if ($method -ne 'HEAD') { $res.OutputStream.Write($bytes, 0, $bytes.Length) }
      $res.OutputStream.Close()
      continue
    }

    if ($path -eq '/download-index') {
      $idxPath = Join-Path $root 'index.html'
      $bytes = [System.IO.File]::ReadAllBytes($idxPath)
      $res.StatusCode = 200
      $res.ContentType = 'text/html; charset=utf-8'
      $res.Headers.Add('Content-Disposition', 'attachment; filename="index.html"')
      $res.ContentLength64 = $bytes.Length
      if ($method -ne 'HEAD') { $res.OutputStream.Write($bytes, 0, $bytes.Length) }
      $res.OutputStream.Close()
      continue
    }

    $reqPath = $path.TrimStart('/')
    if ([string]::IsNullOrEmpty($reqPath)) { $reqPath = 'index.html' }
    if ($reqPath -like 'data/*') {
      $res.StatusCode = 403
      $res.Close()
      continue
    }

    $relPath = $reqPath -replace '/', '\'
    $fullPath = [System.IO.Path]::GetFullPath((Join-Path $root $relPath))
    if (-not $fullPath.StartsWith($root, [System.StringComparison]::OrdinalIgnoreCase) -or -not (Test-Path -LiteralPath $fullPath -PathType Leaf)) {
      $res.StatusCode = 404
      $res.Close()
      continue
    }

    $ext = [System.IO.Path]::GetExtension($fullPath).ToLowerInvariant()
    switch ($ext) {
      '.html' { $res.ContentType = 'text/html; charset=utf-8'; $res.Headers.Add('Cache-Control', 'no-cache, no-store, must-revalidate') }
      '.jpg'  { $res.ContentType = 'image/jpeg'; $res.Headers.Add('Cache-Control', 'public, max-age=3600') }
      '.jpeg' { $res.ContentType = 'image/jpeg'; $res.Headers.Add('Cache-Control', 'public, max-age=3600') }
      '.png'  { $res.ContentType = 'image/png'; $res.Headers.Add('Cache-Control', 'public, max-age=3600') }
      '.css'  { $res.ContentType = 'text/css; charset=utf-8' }
      '.js'   { $res.ContentType = 'application/javascript; charset=utf-8' }
      '.txt'  { $res.ContentType = 'text/plain; charset=utf-8' }
      default { $res.ContentType = 'application/octet-stream' }
    }

    $bytes = [System.IO.File]::ReadAllBytes($fullPath)
    $res.ContentLength64 = $bytes.Length
    if ($method -ne 'HEAD') { $res.OutputStream.Write($bytes, 0, $bytes.Length) }
    $res.OutputStream.Close()
  } catch {
    try { if ($ctx) { $ctx.Response.Abort() } } catch {}
  }
}
