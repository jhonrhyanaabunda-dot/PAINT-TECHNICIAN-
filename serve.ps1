# Tiny static web server with HTTP Range support (needed for video streaming/seeking).
# Run:  powershell -ExecutionPolicy Bypass -File serve.ps1
# Then open:  http://localhost:8000/renato-auto-paint_v5.html
$root = $PSScriptRoot
$port = 8000
$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add("http://localhost:$port/")
$listener.Start()
Write-Host "Serving $root at http://localhost:$port/" -ForegroundColor Green
Write-Host "Open: http://localhost:$port/renato-auto-paint_v5.html" -ForegroundColor Cyan
Write-Host "Press Ctrl+C in this window to stop." -ForegroundColor Yellow

$mime = @{
  '.html'='text/html; charset=utf-8'; '.htm'='text/html; charset=utf-8';
  '.css'='text/css'; '.js'='application/javascript'; '.json'='application/json';
  '.mp4'='video/mp4'; '.webm'='video/webm'; '.mov'='video/quicktime'; '.m4v'='video/x-m4v';
  '.png'='image/png'; '.jpg'='image/jpeg'; '.jpeg'='image/jpeg'; '.gif'='image/gif';
  '.svg'='image/svg+xml'; '.ico'='image/x-icon'; '.webp'='image/webp'; '.woff2'='font/woff2'
}

while ($listener.IsListening) {
  try {
    $ctx = $listener.GetContext()
    $req = $ctx.Request
    $res = $ctx.Response
    $rel = [System.Uri]::UnescapeDataString($req.Url.AbsolutePath.TrimStart('/'))
    if ([string]::IsNullOrEmpty($rel)) { $rel = 'renato-auto-paint_v5.html' }
    $path = Join-Path $root $rel
    if (-not (Test-Path $path -PathType Leaf)) {
      $res.StatusCode = 404; $res.Close(); continue
    }
    $ext = [System.IO.Path]::GetExtension($path).ToLower()
    $res.ContentType = if ($mime.ContainsKey($ext)) { $mime[$ext] } else { 'application/octet-stream' }
    $res.Headers.Add('Accept-Ranges','bytes')

    $fs = [System.IO.File]::OpenRead($path)
    $total = $fs.Length
    $start = 0; $end = $total - 1
    $range = $req.Headers['Range']
    if ($range -and $range -match 'bytes=(\d*)-(\d*)') {
      if ($matches[1] -ne '') { $start = [int64]$matches[1] }
      if ($matches[2] -ne '') { $end = [int64]$matches[2] }
      if ($end -ge $total) { $end = $total - 1 }
      $res.StatusCode = 206
      $res.Headers.Add('Content-Range', "bytes $start-$end/$total")
    } else {
      $res.StatusCode = 200
    }
    $len = $end - $start + 1
    $res.ContentLength64 = $len
    $fs.Position = $start
    $buffer = New-Object byte[] 65536
    $remaining = $len
    try {
      while ($remaining -gt 0) {
        $toRead = [Math]::Min($buffer.Length, $remaining)
        $read = $fs.Read($buffer, 0, $toRead)
        if ($read -le 0) { break }
        $res.OutputStream.Write($buffer, 0, $read)
        $remaining -= $read
      }
    } catch {}
    $fs.Close()
    $res.OutputStream.Close()
  } catch {}
}
