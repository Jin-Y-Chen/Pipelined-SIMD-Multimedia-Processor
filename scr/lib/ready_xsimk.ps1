param(
    [Parameter(Mandatory = $true)]
    [string]$Exe
)

# Do not start xsimk.exe here. It needs xv_simulator_kernel.dll from the
# Vivado lib path, and a bare launch pops a missing-DLL dialog.
if (-not (Test-Path -LiteralPath $Exe)) {
    throw "xsimk.exe not found: $Exe"
}
Unblock-File -Path $Exe -ErrorAction SilentlyContinue
# Touch the file so a pending Windows scan finishes before xsim starts it.
[System.IO.File]::Open($Exe, 'Open', 'Read', 'ReadWrite').Close()
