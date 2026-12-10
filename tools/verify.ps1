param(
    [string]$RepoRoot = (Split-Path -Parent $PSScriptRoot),
    [string]$Godot = "C:\Godot\Godot_v4.7.2-stable_win64_console.exe"
)
$src = Join-Path $RepoRoot "src"
$runners = @(
    "test_runner","phase8_test_runner","phase9_test_runner","phase10_test_runner",
    "phase11_test_runner","phase12_test_runner","phase13_test_runner",
    "phase14_test_runner","phase15_test_runner","phaseA_test_runner",
    "phaseB_test_runner","phaseC_test_runner","phaseD_test_runner",
    "phaseF_test_runner","phaseG_test_runner","phaseH_test_runner",
    "phaseI_test_runner","phaseJ_test_runner",
    "phaseK1_3a_test_runner","phaseK1_3a_bis_test_runner",
    "phaseK1_3a_ter_test_runner","phaseK1_3b_test_runner","phaseK1_3c_test_runner",
    "phaseK1_3e_test_runner","phaseK1_4_test_runner","phaseK1_5_test_runner",
    "phaseK2_1_test_runner","T0_keys_test_runner"
)
$fail = 0
foreach ($r in $runners) {
    & $Godot --headless --path $src "res://tests/$r.tscn" *> $null
    if ($LASTEXITCODE -ne 0) {
        Write-Host "FAIL: $r (exit $LASTEXITCODE)"
        $fail++
    } else {
        Write-Host "OK:   $r"
    }
}
# Smoke test: configured main menu runs 300 frames. T0 covers New Game separately.
& $Godot --headless --path $src --quit-after 300 *> $null
if ($LASTEXITCODE -ne 0) {
    Write-Host "FAIL: smoke test (exit $LASTEXITCODE)"
    $fail++
} else {
    Write-Host "OK:   smoke test (main menu, 300 frames)"
}
Write-Host ""
if ($fail -eq 0) {
    Write-Host "VERIFY: ALL PASS"
} else {
    Write-Host "VERIFY: $fail FAILURES"
}
exit $fail
