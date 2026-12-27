param([switch]$Clean)
$ErrorActionPreference = 'Stop'

function Resolve-RealPython {
    $oldEAP = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        foreach ($pair in @(
            @('py', '-3'),
            @('python3'),
            @('python')
        )) {
            $exe = $pair[0]
            $cmd = Get-Command $exe -ErrorAction SilentlyContinue
            if (-not $cmd) { continue }
            if ($pair.Length -gt 1) {
                $ver = (& $exe $pair[1] --version 2>&1) | Out-String
            } else {
                $ver = (& $exe --version 2>&1) | Out-String
            }
            if (($LASTEXITCODE -eq 0) -and ($ver -match 'Python\s+3\.')) {
                return $pair
            }
        }
        $localPy = Get-ChildItem -Path "$env:LOCALAPPDATA\Programs\Python\Python*\python.exe" -ErrorAction SilentlyContinue | Sort-Object FullName -Descending | Select-Object -First 1
        if ($localPy) {
            return @($localPy.FullName)
        }
    } finally {
        $ErrorActionPreference = $oldEAP
    }
    return $null
}

function Invoke-Py($pyCmd, [string[]]$pyArgs) {
    if ($pyCmd.Length -gt 1) {
        & $pyCmd[0] $pyCmd[1] @pyArgs
    } else {
        & $pyCmd[0] @pyArgs
    }
}

function Convert-ToWslPath([string]$winPath) {
    $full = (Resolve-Path $winPath).Path -replace '\\', '/'
    if ($full -match '^([A-Za-z]):/(.*)$') {
        return "/mnt/$($matches[1].ToLower())/$($matches[2])"
    }
    throw "Cannot convert path to WSL: $winPath"
}

Write-Host "== environment check =="
$pyCmd = Resolve-RealPython
if ($pyCmd) {
    $pyVer = (Invoke-Py $pyCmd @('--version')) 2>&1
    Write-Host "python:       FOUND ($pyVer via $($pyCmd -join ' '))"
    $scapyOut = (Invoke-Py $pyCmd @('-c', 'import scapy; print(scapy.__version__)')) 2>&1
    if ($LASTEXITCODE -eq 0) { Write-Host "scapy:        FOUND ($scapyOut)" }
    else { Write-Host "scapy:        MISSING" }
} else {
    Write-Host "python:       MISSING"
    Write-Host "scapy:        MISSING"
}

$hasNativeIverilog = [bool](Get-Command iverilog -ErrorAction SilentlyContinue)
$hasNativeVvp = [bool](Get-Command vvp -ErrorAction SilentlyContinue)
$hasNativeVerilator = [bool]((Get-Command verilator -ErrorAction SilentlyContinue) -or (Get-Command verilator_bin.exe -ErrorAction SilentlyContinue))
$hasNativeYosys = [bool](Get-Command yosys -ErrorAction SilentlyContinue)
$hasNativeP4c = [bool](Get-Command p4c -ErrorAction SilentlyContinue)
$hasNativeSw = [bool](Get-Command simple_switch -ErrorAction SilentlyContinue)
$hasWsl = [bool](Get-Command wsl -ErrorAction SilentlyContinue)
$useWsl = $false

if ($hasNativeIverilog -and $hasNativeVvp) {
    Write-Host "iverilog/vvp: FOUND (native)"
} else {
    Write-Host "iverilog/vvp: MISSING (native)"
}
if ($hasNativeVerilator) { Write-Host "verilator:    FOUND (native)" } else { Write-Host "verilator:    MISSING (native)" }
if ($hasNativeYosys) { Write-Host "yosys:        FOUND (native)" } else { Write-Host "yosys:        MISSING (native)" }
if ($hasNativeP4c) { Write-Host "p4c:          FOUND (native)" } else { Write-Host "p4c:          MISSING (native)" }
if ($hasNativeSw) { Write-Host "simple_switch:FOUND (native)" } else { Write-Host "simple_switch:MISSING (native)" }
if (Get-Command docker -ErrorAction SilentlyContinue) {
    $dImg = docker image inspect p4lang/p4c:latest --format '{{.Id}}' 2>&1
    if ($LASTEXITCODE -eq 0) { Write-Host "p4lang/p4c:   FOUND (docker image)" } else { Write-Host "p4lang/p4c:   MISSING (docker image)" }
} else {
    Write-Host "docker:       MISSING"
}

if (-not ($hasNativeIverilog -and $hasNativeVvp -and $hasNativeVerilator -and $hasNativeYosys) -and $hasWsl) {
    $wslCheck = wsl -d Ubuntu -- sh -c 'which iverilog vvp verilator yosys yosys-smtbmc z3 nextpnr-ecp5 make p4c simple_switch 2>/dev/null || true'
    Write-Host "wsl Ubuntu tools:"
    $wslCheck | ForEach-Object { Write-Host "  FOUND: $_" }
    if (($wslCheck -match 'iverilog') -and ($wslCheck -match 'vvp')) {
        $useWsl = $true
    }
}

if (-not $pyCmd) { throw "Real Python not found; install Python 3 before running verification." }

if ($Clean) { Remove-Item -Recurse -Force build -ErrorAction SilentlyContinue }
New-Item -ItemType Directory -Force -Path build | Out-Null

Write-Host "== no-comment check =="
Invoke-Py $pyCmd @('scripts\check_no_comments.py', '.')
if ($LASTEXITCODE -ne 0) { throw "no-comment check failed" }

if ($useWsl) {
    $wslRepo = Convert-ToWslPath (Get-Location).Path
    Write-Host "== delegating lint/yosys/sim to WSL Ubuntu (make verify-hdl) =="
    & wsl -d Ubuntu -- make -C $wslRepo verify-hdl
    if ($LASTEXITCODE -ne 0) { throw "WSL HDL verification failed" }
} elseif ($hasNativeIverilog -and $hasNativeVvp) {
    $rtl = (Get-ChildItem rtl\*.v).FullName
    Write-Host "== iverilog lint =="
    & iverilog -g2005 -Wall -I rtl -o build\lint.vvp @rtl
    if ($LASTEXITCODE -ne 0) { throw "iverilog lint failed" }
    if ($hasNativeVerilator) {
        $vbin = if (Get-Command verilator -ErrorAction SilentlyContinue) { 'verilator' } else { 'verilator_bin.exe' }
        & $vbin --lint-only -Wall --top-module netcore_x1_top -Irtl @rtl
        if ($LASTEXITCODE -ne 0) { throw "verilator lint failed" }
    } else {
        Write-Host "verilator lint: SKIPPED (tool not installed)"
    }
    if ($hasNativeYosys) {
        Write-Host "== yosys check and stat =="
        $ys = "read_verilog -Irtl rtl/*.v`nhierarchy -check -top netcore_x1_top`nproc`nopt`ncheck -assert`nstat`n"
        Set-Content -Path build\ys_top.ys -Value $ys -Encoding ascii
        & yosys -s build\ys_top.ys | Tee-Object -FilePath build\yosys_top.log
        if ($LASTEXITCODE -ne 0) { throw "yosys failed" }
    } else {
        Write-Host "yosys: SKIPPED (tool not installed)"
    }
    $suites = @(
        @('tb_parser', 'tb_parser_512b', @('rtl\netcore_parser_512b.v', 'tb\tb_parser_512b.v')),
        @('tb_cdc', 'tb_cdc_async_fifo', @('rtl\cdc_async_fifo.v', 'tb\tb_cdc_async_fifo.v')),
        @('tb_tcam', 'tb_tcam_banked', @('rtl\tcam_acl_lookup.v', 'tb\tb_tcam_banked.v')),
        @('tb_stage1', 'tb_stage1_acl', @('rtl\netcore_ma_stage1_acl.v', 'tb\tb_stage1_acl.v')),
        @('tb_stage2', 'tb_stage2_lpm_csum', @('rtl\lpm_ipv4_lookup.v', 'rtl\netcore_ma_stage2_lpm.v', 'tb\tb_stage2_lpm_csum.v')),
        @('tb_top', 'tb_netcore_x1_top', ($rtl + @('tb\tb_netcore_x1_top.v')))
    )
    foreach ($s in $suites) {
        Write-Host "== $($s[0]) =="
        & iverilog -g2005 -Wall -I rtl -s $s[1] -o "build\$($s[0]).vvp" @($s[2])
        if ($LASTEXITCODE -ne 0) { throw "compile failed: $($s[0])" }
        & vvp "build\$($s[0]).vvp"
        if ($LASTEXITCODE -ne 0) { throw "sim failed: $($s[0])" }
    }
} else {
    Write-Host "HDL lint/yosys/sim: SKIPPED (iverilog/vvp not installed)"
}

Write-Host "== test vectors =="
Invoke-Py $pyCmd @('scripts\gen_test_vectors.py')
if ($LASTEXITCODE -ne 0) { throw "gen_test_vectors failed" }

Write-Host "== P4 BMv2 check =="
Invoke-Py $pyCmd @('scripts\run_bmv2_check.py')
if ($LASTEXITCODE -ne 0) { throw "run_bmv2_check failed" }

Write-Host "VERIFY DONE"
