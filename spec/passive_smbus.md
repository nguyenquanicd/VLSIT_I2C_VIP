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
