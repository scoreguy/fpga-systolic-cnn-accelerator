$ErrorActionPreference='Stop'
Push-Location $PSScriptRoot
try {
 foreach($n in 'w','b','mult','shift'){ Copy-Item "../sim/$n.hex" . }
 & xvlog -sv ../rtl/mac_lane.v ../rtl/requant.v ../rtl/pointwise.v ../sim/integration.sv live_top.sv
 if($LASTEXITCODE){throw "xvlog failed"}
 & xelab live_top -debug typical -s live_top
 if($LASTEXITCODE){throw "xelab failed"}
 python dashboard.py
} finally { Pop-Location }
