open_wave_database viewer.wdb
create_wave_config
foreach s {e0 activation weight product sum cycles macs} {add_wave -radix dec /live_top/$s}
catch {zoom_wave -from 2850ns -to 3080ns}

