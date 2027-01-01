# SMBus controller SCL timeout and STOP recovery

Set `smb_controller_clock_low_timeout` on `i2c_if` before starting SMBus traffic. A zero value leaves the option disabled. A value such as `30ms` lies inside the SMBus 3.3.1 timeout window. The timer measures one continuous resolved SCL low interval, including local and remote holds. High and unknown levels end the measured interval.

Use a positive `smb_controller_stop_timeout` with detection enabled. The default allows up to 35 ms for the recovery attempt. Expiry aborts the active command, clears partial read data and returns status 6. It increments `smb_controller_clock_low_timeouts`.

After START and while it owns the bus, the controller prepares SDA low with SCL held low, releases SCL and waits for it to rise before releasing SDA to issue STOP. The recovery counter `smb_controller_recovery_stops` increments when both resolved lines are observed high after the STOP attempt. If the bus remains held, both local outputs are released by the end of the recovery budget. When timeout occurs before START, the controller releases its outputs without issuing STOP.

The feature applies to ordinary SMBus calls and to SMBus-backed operations such as ARP. For `smb_deadline`, the overall command deadline also bounds STOP recovery. If that deadline expires first, the controller releases both outputs and returns status 6. Allow enough deadline time for the detection and recovery intervals when using both limits.

[SMBus 3.3.1 Table 2, Note 3 and §4.2.3](https://smbus.org/specs/SMBus_3_3_1_20241020.pdf#page=20)
