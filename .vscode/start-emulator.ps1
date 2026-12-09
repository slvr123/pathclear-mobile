# Boots the "pixel" AVD if it isn't running, then waits until Android has finished booting.
$sdk = if ($env:ANDROID_HOME) { $env:ANDROID_HOME } else { 'C:\Android\Sdk' }
$adb = "$sdk\platform-tools\adb.exe"
if (-not (& $adb devices | Select-String '^emulator-5554\s+device')) {
    Start-Process "$sdk\emulator\emulator.exe" -ArgumentList '-avd', 'pixel', '-gpu', 'host' -WindowStyle Hidden
    & $adb -s emulator-5554 wait-for-device
    while ((& $adb -s emulator-5554 shell getprop sys.boot_completed 2>$null) -ne '1') { Start-Sleep 1 }
}
