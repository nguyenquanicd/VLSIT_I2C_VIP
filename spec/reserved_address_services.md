# I2C General Call and Device ID

These services use the open-drain controller, responder and passive decoder. They can share the bus with ordinary seven- and ten-bit targets and existing SMBus policies. The responder options are disabled until configured.

## General Call

The controller's `general_call(command, payload, budget, acknowledged, status)` sends a write to address 00h. For 04h and 06h, supply an empty payload. For hardware General Call, supply the seven-bit source address in bits 7:1 of the command and set bit zero. These commands may carry following data. The acknowledgement count includes the command byte and each accepted payload byte. An ACK only establishes that at least one target pulled SDA low for that byte.

Before starting the responder, call `configure_general_call(reset_enable, program_enable, hw_address)` to opt into 06h, 04h, or both. The optional seven-bit hardware address supplies the programmed address. On an accepted 06h the digital responder resets its storage pointer, busy timer and pending alert/query state. Its stored array contents are retained. An accepted 04h changes the address when a hardware value is configured and preserves the volatile state. When an ARP-enabled target accepts a new hardware address, it enables that address and clears the resolved flag. Choose hardware addresses that avoid collisions with other devices and SMBus aliases.

Call `allow_hardware_general_call(source_address, max_payload)` for each allowed hardware source. Zero permits an unbounded payload within the controller's transaction budget. Targets NACK unsupported commands or bytes outside their configured policy. A responder publishes a `GENERAL_CALL` packet with its own ACK decisions in `side`. The passive transfer method `get_general_call()` returns the command and captured payload. Its `ninth` queue contains the resolved data ACK/NACK samples.

## Device ID

Set the target's seven-bit address and call `configure_device_id(manufacturer, part, revision)` before starting it. The three fields are 12, 9 and 3 bits. The responder ACKs F8h and the matching target selector, ignores the selector's low bit, and accepts F9h for the selected target on the immediately following repeated START. STOP, a different next address, or a NACK ends the selection. An acknowledged read clocks out the three ID bytes most significant first and repeats the same image when the controller continues to ACK.

Call `read_device_id(target, budget, identification, status)` to send the reserved write and read phases together and NACK the third byte. The controller helper reports the complete 24-bit result on success. Use the generic combined-transfer API to request a shorter Device ID read or more than three bytes. The passive monitor records the acknowledged target selector on the related read. `get_device_id()` returns a complete observed ID when the byte ACK/NACK sequence and any repeated ID bytes are consistent.

## UVM

Use `i2c_reserved_seq`. Set `p_device_id` for Device ID and pass `p_target`; for General Call fill `p_command` and `p_payload`. Set `p_budget` for either operation. The command reports `p_status` and the applicable result. The controller helpers and UVM sequence accept the existing optional High-speed controller code and tick settings.

Runtime qualification is deferred.

[NXP UM10204, General Call and Device ID](https://www.nxp.com/docs/en/user-guide/UM10204.pdf#page=17)
