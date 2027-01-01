# SMBus controller clock extension

Configure `smb_controller_extra_low` and `smb_controller_stretch_limit` on the controller's `i2c_if`. These settings apply to `smbus` and the routines and sequences that call it, including deadline-bounded SMBus and ARP commands. Each SMBus invocation copies the configured schedule. An empty queue preserves the existing timing.

Each schedule element adds that duration after the nominal SCL low timing and before the controller releases SCL. The first element applies to the first address bit. Following elements apply in wire order, including the ninth clock of a byte and the SCL releases for repeated START and STOP. Use zero to skip a phase. Missing entries add zero time.

~~~systemverilog
host.smb_controller_extra_low = '{6ms, 6ms};
host.smb_controller_stretch_limit = 10ms;
~~~

The example adds 6 ms to the first address bit and 4 ms to the second. The controller applies the cap from START through the first acknowledgment, between acknowledgment cycles, and from the last acknowledgment cycle to STOP. Each ACK or NACK clock starts a new interval. A repeated START setup phase between those clocks consumes part of the same budget as the following address byte.

A configured limit clips an excessive scheduled delay and continues the transfer. Read `smb_controller_limited_phases` to count clipped phases. Clear the counter before a measurement if a per-command count is needed. A zero limit leaves scheduled delays unrestricted. Target-driven stretching after controller release and the nominal bit timing are outside this budget. The overall deadline still measures elapsed transaction time, including both endpoints' stretching.

[SMBus 3.3.1 Table 2, Note 6 and §4.2.3](https://smbus.org/specs/SMBus_3_3_1_20241020.pdf#page=20)
