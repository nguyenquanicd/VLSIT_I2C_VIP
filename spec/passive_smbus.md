# Passive SMBus decoding

Register the expected [SMBus operations](smbus.md) on i2c_cfg before starting the monitor and enable en_monitor_ap. Connect a subscriber for i2c_smb_record to agent.monitor.smb_observed. The existing segment port remains available for every transaction. The decoder reads resolved wire samples independently of the controller and target. Registration is local to this monitor.

* map_smb(addr,cmd,op,pec) selects one operation per seven-bit address and command byte. Re-registering replaces a rule. SEND_BYTE uses the command byte as its data. For commandless reads select one of QUICK_READ, RECEIVE_BYTE or ALERT_RESPONSE per address. For commandless writes select QUICK_WRITE or HOST_NOTIFY. These ignore cmd. Use address 08h for Host Notify and 0Ch for Alert Response. Quick operations and Host Notify reject PEC. Host Notify consumes all writes to its configured address.
* A registered read or process call with a command holds the write observation until the next segment. A repeated START must lead to a read from the same address. The CRC includes both headers, the command, any count octets and payload in wire order. The PEC byte is excluded. Set smb_limit to the maximum block length, including the combined payload limit for block process calls. The default is 255.
* outgoing and incoming exclude the command, counts and PEC. Host Notify retains the reporting address octet followed by the two data bytes. Inspect command only for command-based formats. Data stays in wire order.
* ok() combines framing_error, length_error, ack_error and pec_error. A NACK on the last read byte is expected. Missing required PEC, unknown CRC input or a mismatched byte raises pec_error. Inspect pec_present, observed_pec and expected_pec when use_pec is set. A rejected address with no command may be indistinguishable from an address-only probe. Unmapped commands and ten-bit traffic remain on the original segment port.

Use a separate configuration for traffic that assigns different semantics to identical headers and commands. The example selects a legacy 32-byte block budget.

~~~systemverilog
  import i2c_vip_pkg::*;
  import i2c_service_types::*;
  function automatic void setup_bus(i2c_cfg cfg);
    cfg.smb_limit=32;
    if(!cfg.map_smb(7'h50,8'h12,READ_WORD,1)) return;
    if(!cfg.map_smb(7'h50,8'h13,BLOCK_PROCESS_CALL,1)) return;
    if(!cfg.map_smb(7'h50,8'h14,WRITE_64,0)) return;
    if(!cfg.map_smb(7'h51,0,RECEIVE_BYTE,1)) return;
    if(!cfg.map_smb(7'h08,0,HOST_NOTIFY,0)) return;
  endfunction
~~~


Runtime qualification remains NOT_RUN.

## Scripted packet error checking

See [Carry SMBus PEC across scripted repeated START segments](combined_pec.md). Runtime qualification remains NOT_RUN.

## Address Resolution Protocol

With `en_monitor_ap` enabled, subscribe to `agent.monitor.arp_observed` for typed observations at SMBus address 61h. The monitor recognizes Prepare to ARP, general and directed Reset Device, general and directed Get UDID, and Assign Address. No command registration is needed. The existing raw transfer and registered SMBus observation ports remain available.

For Get UDID, the monitor combines the command write with the immediate repeated START read at 61h. For Assign Address it decodes the block write directly. Both carry a count of 17, the 128-bit UDID and the reported or assigned address. A general Get UDID reply with an address octet of FFh reports no valid address. The decoder ignores bit 0 of an Assign Address address octet, and the target responder accepts either bit value when the address and PEC are valid. For directed commands, `command_address` identifies the target encoded in the command byte.

Inspect `ok()` before using an observation to update inventory. The record distinguishes framing, length, ACK and PEC errors. For Get UDID the PEC includes both address headers and both segments. A NACK on the last read byte is expected. A missing or unrelated continuation publishes a framing error and clears the pending command.

[SMBus 3.3.1, ARP command definitions](https://smbus.org/specs/SMBus_3_3_1_20241020.pdf#page=54) · [Assign Address](https://smbus.org/specs/SMBus_3_3_1_20241020.pdf#page=57)
