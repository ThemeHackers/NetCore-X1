# run_all.ps1 - Windows equivalent of `make verify` (no make required).
# Usage:  pwsh -File scripts\run_all.ps1 [-Clean]
param([switch]$Clean)
$ErrorActionPreference = 'Stop'
$env:PATH = 'C:\iverilog\bin;' + $env:PATH
# OSS CAD Suite (Yosys/Verilator/GTKWave) if present at the default location
if (Test-Path 'D:\tools\oss-cad-suite\bin') {
    $env:PATH = 'D:\tools\oss-cad-suite\bin;D:\tools\oss-cad-suite\lib;' + $env:PATH
    $env:VERILATOR_ROOT = 'D:\tools\oss-cad-suite\share\verilator'
}
if ($Clean) { Remove-Item -Recurse -Force build -ErrorAction SilentlyContinue }
New-Item -ItemType Directory -Force -Path build | Out-Null

function Run-Sim($name, $top, $files) {
    Write-Host "== $name =="
    & iverilog -g2005 -Wall -I rtl -s $top -o "build\$name.vvp" @files
    if ($LASTEXITCODE -ne 0) { throw "compile failed: $name" }
    & vvp "build\$name.vvp"
    if ($LASTEXITCODE -ne 0) { throw "sim failed: $name" }
}

Write-Host "== lint (iverilog -Wall, all RTL) =="
$rtl = (Get-ChildItem rtl\*.v).FullName
& iverilog -g2005 -Wall -I rtl -o build\lint.vvp @rtl
if ($LASTEXITCODE -ne 0) { throw "lint compile failed" }
if (Get-Command verilator_bin.exe -ErrorAction SilentlyContinue) {
    & verilator_bin.exe --lint-only -Wall -Irtl @rtl
    if ($LASTEXITCODE -ne 0) { throw "verilator lint failed" }
} else { Write-Host "verilator lint: SKIPPED (tool not installed)" }

Write-Host "== yosys structural check (per-module hierarchy/proc/opt/check) =="
if (Get-Command yosys -ErrorAction SilentlyContinue) {
    # TCAM is excluded at full scale: unrolling its behavioral compare arrays
    # exhausts Yosys memory in proc (std::bad_alloc) even at reduced params;
    # the real block is a Hard TCAM macro (see docs/architecture.md).
    $ysMods = @(
        @('netcore_parser_512b','rtl\netcore_parser_512b.v'),
        @('netcore_ma_stage1_acl','rtl\netcore_ma_stage1_acl.v'),
        @('netcore_ma_stage2_lpm','rtl\netcore_ma_stage2_lpm.v'),
        @('lpm_ipv4_lookup','rtl\lpm_ipv4_lookup.v'),
        @('crypto_policy_exact','rtl\crypto_policy_exact.v'),
        @('netcore_deparser_512b','rtl\netcore_deparser_512b.v'),
        @('pkt_buffer_ctrl','rtl\pkt_buffer_ctrl.v'),
        @('cdc_async_fifo','rtl\cdc_async_fifo.v')
    )
    $oldEAP = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    foreach ($m in $ysMods) {
        $ys = "read_verilog -Irtl $($m[1])`nhierarchy -top $($m[0])`nproc`nopt`ncheck`n"
        Set-Content -Path "build\ys_$($m[0]).ys" -Value $ys -Encoding ascii
        & yosys -q -s "build\ys_$($m[0]).ys" *> "build\yosys_$($m[0]).log"
        if ($LASTEXITCODE -ne 0) { $ErrorActionPreference = $oldEAP; throw "yosys check failed: $($m[0]) (see build\yosys_$($m[0]).log)" }
        Write-Host "  yosys $($m[0]): PASS"
    }
    $ErrorActionPreference = $oldEAP
    Write-Host "yosys: PASS per-module (tcam_acl_lookup excluded: behavioral array unroll, Hard IP macro)"
} else { Write-Host "yosys: SKIPPED (tool not installed)" }

Run-Sim tb_parser tb_parser_512b @('rtl\netcore_parser_512b.v','tb\tb_parser_512b.v')
Run-Sim tb_cdc tb_cdc_async_fifo @('rtl\cdc_async_fifo.v','tb\tb_cdc_async_fifo.v')
Run-Sim tb_tcam tb_tcam_banked @('rtl\tcam_acl_lookup.v','tb\tb_tcam_banked.v')
Run-Sim tb_stage1 tb_stage1_acl @('rtl\netcore_ma_stage1_acl.v','tb\tb_stage1_acl.v')
Run-Sim tb_stage2 tb_stage2_lpm_csum @('rtl\lpm_ipv4_lookup.v','rtl\netcore_ma_stage2_lpm.v','tb\tb_stage2_lpm_csum.v')
Run-Sim tb_top tb_netcore_x1_top ($rtl + @('tb\tb_netcore_x1_top.v'))

python scripts\gen_test_vectors.py
python scripts\run_bmv2_check.py
Write-Host "VERIFY DONE (see reports\verification_report.md)"
