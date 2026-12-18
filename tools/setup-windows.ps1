$ErrorActionPreference = 'Stop'

$project = Join-Path (Split-Path -Parent $PSScriptRoot) 'game'
$addons = Join-Path $project 'addons'
$extension = Join-Path $addons 'webrtc_native'
$manifest = Join-Path $extension 'webrtc_native.gdextension'
$dll = Join-Path $extension 'lib\libwebrtc_native.windows.template_debug.x86_64.dll'

if ((Test-Path -LiteralPath $manifest -PathType Leaf) -and
    (Test-Path -LiteralPath $dll -PathType Leaf)) {
    Write-Host 'WebRTC Native is already installed.'
    exit 0
}

$url = 'https://github.com/godotengine/webrtc-native/releases/download/1.2.2-stable/godot-extension-webrtc_native.zip'
$expectedHash = '98e9446921740d995bd9ca1be48798dc3c2ceed51e044a25ce18b3cff11f56e5'
$temp = Join-Path ([IO.Path]::GetTempPath()) ('windhalos-' + [Guid]::NewGuid())
$archive = Join-Path $temp 'webrtc.zip'
try {
    New-Item -ItemType Directory -Path $temp | Out-Null
    Write-Host 'Downloading WebRTC Native for Windhalos...'
    Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $archive
    if ((Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash -ne $expectedHash) {
        throw 'The WebRTC archive failed its SHA-256 check.'
    }
    Expand-Archive -LiteralPath $archive -DestinationPath $temp
    New-Item -ItemType Directory -Force -Path $addons | Out-Null
    Copy-Item -LiteralPath (Join-Path $temp 'addons\webrtc_native') -Destination $addons -Recurse -Force
    if (!(Test-Path -LiteralPath $manifest) -or !(Test-Path -LiteralPath $dll)) {
        throw 'The WebRTC Native manifest or Windows DLL is missing.'
    }
    Write-Host 'Setup complete. Open game/project.godot, or restart Godot if it is open, and press F5.'
} finally {
    if (Test-Path -LiteralPath $temp) {
        Remove-Item -LiteralPath $temp -Recurse -Force
    }
}
