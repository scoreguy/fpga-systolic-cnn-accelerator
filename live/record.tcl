foreach s {weight activation product sum cycles macs e0} { log_wave /live_top/$s }
run all
quit
