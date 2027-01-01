# SMBus target clock-low timeout

Set `smb_clock_low_timeout` on `i2c_responder_if` before calling `serve()`. The default zero disables the option. Enable SMBus commands or ARP on the responder. For the SMBus 3.3.1 timing window, use a limit such as `30ms`. The limit measures one uninterrupted LOW interval on the resolved SCL line. It includes the target's own stretching, even while the target waits for a reactive reply. A rise or an unknown level interrupts the measured interval.

At expiry the target cancels the active protocol task, releases both open-drain outputs, clears the in-flight repeated-START context and invalidates the corresponding reply tickets. The responder reports one `SMBUS_CLOCK_LOW_TIMEOUT` observation with code 6 and increments `smb_clock_low_timeouts`. This observation has no payload and does not require a reply. Read it from the responder's requests mailbox or from its UVM `observed` port.

The target waits for the stuck interval to end and then listens for a new START. An interface timeout retains the configured address, ARP lease, alert state, queued replies and stored data. Any earlier side effects and consumed replies persist. Hardware reset continues to follow the configured reset and mailbox-flush policy and clears the timeout counter. On a mixed I2C/SMBus alias setup the timeout covers the shared wire, so it can also abort a raw transfer that holds the same SCL low.

[SMBus 3.3.1 §4.2.2 and Table 2](https://smbus.org/specs/SMBus_3_3_1_20241020.pdf#page=17)
