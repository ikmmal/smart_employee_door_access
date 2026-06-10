# PowerShell script to add flutterfire alias
# Run this once to add flutterfire command to your PATH

# Add flutterfire to PATH for current session
$flutterfirePath = "$env:USERPROFILE\.pub-cache\bin"
if (Test-Path $flutterfirePath) {
    $env:Path += ";$flutterfirePath"
    Write-Host "✅ FlutterFire path added to current session"
    Write-Host "To make it permanent, add this to your PowerShell profile:"
    Write-Host '$env:Path += ";$env:USERPROFILE\.pub-cache\bin"'
} else {
    Write-Host "⚠️  FlutterFire not found in expected location"
    Write-Host "Use: dart pub global run flutterfire_cli:flutterfire configure"
}
