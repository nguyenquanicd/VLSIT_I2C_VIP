# SMBus cumulative target stretch limit

Set `smb_target_stretch_limit` on `i2c_responder_if` before calling `serve()`. Enable SMBus or ARP. Use `25ms` for the SMBus 3.3.1 target limit, or choose a shorter budget for simulation. Zero disables the limit.

The budget covers one message from START to STOP. Repeated START does not refill it. Each assertion of the target's local SCL low driver consumes time, including per-byte delay, ARP and reactive SMBus reply waits. A controller-only SCL low interval consumes none of this target's budget. When both drivers hold SCL low, the entire local hold counts toward the budget. This provides a conservative upper bound on clock extension with resolved SCL wiring.

If the budget is exhausted while the target still holds SCL low, the responder releases SCL and SDA, cancels in-flight processing and invalidates pending reply tickets. It publishes `SMBUS_TARGET_STRETCH_TIMEOUT` with code 6 to the interface requests mailbox and UVM observation path and increments `smb_target_stretch_timeouts`. The notification requires no reply. The next START begins a new message once the stuck low interval ends. Previous storage effects and completed transfers are retained. Hardware reset clears the counter.

The [continuous SCL low timeout](smbus_clock_timeout.md) may be enabled independently. Both limits can apply on a shared raw I2C and SMBus alias wire.

[SMBus 3.3.1 Table 2, Note 5](https://smbus.org/specs/SMBus_3_3_1_20241020.pdf#page=20)
