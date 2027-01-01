# SMBus suspend and resume

`i2c_smb_suspend_if` models the system manager for the optional active-low `SMBSUS#` signal. Connect its resolved `scl` and `sda` inputs to the bus, and connect its `scl_low` and `sda_low` outputs as extra open-drain drivers. Connect its single-driver `smbsus_n` output to each participating `i2c_if` and `i2c_responder_if`. Set `smb_suspend_aware` on those endpoints. Endpoints with the default configuration can represent devices that remain active during suspend.

## Enter suspend after STOP

Call `enter_suspend(keep_bus_powered, sus_to_scl, scl_to_sda, accepted)` while the bus is idle. The system policy supplies any desired delay after STOP. The manager rejects a request when a transaction or power transition is active. With `keep_bus_powered=1`, both bus lines remain available to signal a wake request. With `keep_bus_powered=0`, the model pulls SCL low and then SDA low after asserting `SMBSUS#`. The two time arguments configure the line sequencing.

```systemverilog
tri1 scl, sda;
wire smbsus_n, manager_scl_low, manager_sda_low;
i2c_smb_suspend_if manager(rst_n, scl, sda, smbsus_n,
                           manager_scl_low, manager_sda_low);
assign scl = manager_scl_low ? 1'b0 : 1'bz;
assign sda = manager_sda_low ? 1'b0 : 1'bz;
assign controller.smbsus_n = smbsus_n;
assign target.smbsus_n = smbsus_n;
```

## Resume or wake on START

- Call `resume(delay_to_resume, accepted)` for a system-controlled resume. For a bus that was held low, the manager releases SDA while SCL is still low, then releases SCL and waits for both lines to return high before raising `SMBSUS#`.
- To wake on a START from an always-on controller, set `wake_on_start` and `wake_delay` before entering powered suspend. The manager counts those wake requests in `wake_requests` and raises `SMBSUS#` after the configured delay. Send the intended transfer after resume if the transaction that generated START occurred while the target was sleeping.
- A suspend-aware controller rejects new SMBus services with `SMB_STATUS_SUSPENDED` (13) while `SMBSUS#` is low or unresolved. A suspend-aware responder releases the bus and SMBALERT#, ends any in-flight response and invalidates outstanding reply tickets. ARP provisioning, register storage and pending alert state persist through suspend. The target listens for a fresh START once `SMBSUS#` is high.

The manager expects the normal bus pull-ups to remain modeled. Its open-drain outputs model the low line levels shown for an unpowered bus. Supply voltages, current and analog transition shapes are outside this interface.

[SMBus 3.3.1, Appendix A.1 and Table 13](https://smbus.org/specs/SMBus_3_3_1_20241020.pdf#page=72) · [Wake on START](https://smbus.org/specs/SMBus_3_3_1_20241020.pdf#page=73)
