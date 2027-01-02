# SMBus controller SCL timeout and STOP recovery

Set `smb_controller_clock_low_timeout` on `i2c_if` before starting SMBus traffic. A zero value leaves the option disabled. A value such as `30ms` lies inside the SMBus 3.3.1 timeout window. The timer measures one continuous resolved SCL low interval, including local and remote holds. High and unknown levels end the measured interval.

Use a positive `smb_controller_stop_timeout` with detection enabled. The default allows up to 35 ms for the recovery attempt. Expiry aborts the active command, clears partial read data and returns status 6. It increments `smb_controller_clock_low_timeouts`.

After START and while it owns the bus, the controller prepares SDA low with SCL held low, releases SCL and waits for it to rise before releasing SDA to issue STOP. The recovery counter `smb_controller_recovery_stops` increments when both resolved lines are observed high after the STOP attempt. If the bus remains held, both local outputs are released by the end of the recovery budget. When timeout occurs before START, the controller releases its outputs without issuing STOP.

The feature applies to ordinary SMBus calls and to SMBus-backed operations such as ARP. For `smb_deadline`, the overall command deadline also bounds STOP recovery. If that deadline expires first, the controller releases both outputs and returns status 6. Allow enough deadline time for the detection and recovery intervals when using both limits.

[SMBus 3.3.1 Table 2, Note 3 and §4.2.3](https://smbus.org/specs/SMBus_3_3_1_20241020.pdf#page=20)

## Recovery when SDA is held low at STOP

Set `smb_controller_data_low_timeout` on `i2c_if` to enable the controller recovery recommended in SMBus 3.3.1 §4.2.5. The default zero disables it. Use `35ms` for the SDA observation interval and the default `35ms` for `smb_controller_data_reset_hold` when modeling `tTIMEOUT,MAX`. Both values may be shortened for an accelerated simulation. The same positive `smb_controller_stop_timeout` bounds the final STOP attempt.

The controller qualifies a continuous SDA LOW interval after it releases its own SDA drive at the end of a transaction with SCL HIGH. A normal SDA rise completes STOP. If SCL changes during qualification, the controller leaves both outputs released and returns 3. An unknown SDA sample with SCL still high returns 7. A stuck SDA detected before START follows the existing bus-busy path.

At expiry the controller records the timeout, keeps SDA released and holds SCL LOW for the configured reset interval. The controller's SCL watchdog ignores this intentional hold. The target's SCL-low timer and a passive monitor can still observe it. After the hold, the controller prepares and attempts a STOP, then releases both outputs. The interrupted command returns 6 and discards partial read data, including when the recovery STOP succeeds. No command is retransmitted automatically.

Read `smb_controller_data_low_timeouts`, `smb_controller_data_reset_holds` and `smb_controller_data_recovery_stops` for detected faults, completed SCL reset holds and observed STOP completions. A short `smb_deadline` or a driver watchdog can end the command during recovery. To observe the full sequence, budget for the original transfer, the SDA observation interval, the SCL reset hold and the STOP attempt. Runtime qualification remains NOT_RUN.

[SMBus 3.3.1 §4.2.5, SMBDAT low timeout](https://smbus.org/specs/SMBus_3_3_1_20241020.pdf#page=22)
