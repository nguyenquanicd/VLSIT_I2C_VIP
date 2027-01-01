# I2C storage with SMBus ARP and command routing

A seven-bit responder can handle ARP and expose its pointer or EEPROM storage at the device's current address. Enable arp_enabled and configure a unique UDID before serve. The responder processes ARP at 61h, NACKs storage accesses when it has no valid address, and uses the address assigned by a successfully accepted ARP Assign Address command. ARP remains available while EEPROM storage is busy. ARP address changes preserve committed bytes and the pointer.

For SMBus command traffic on the same responder, enable smb_enabled and call configure_smb_alias with a distinct fixed seven-bit address before serve. The alias receives configured SMBus commands and their PEC or combined transactions. The storage address receives raw pointer transfers. The alias remains addressable while the storage address is unresolved or busy. Register the fixed alias as occupied with the ARP controller to avoid assignments to it for other devices. This responder also rejects assignments that would collide with its alias.

```systemverilog
import i2c_responder_pkg::*;
import i2c_service_types::*;

task automatic serve_peer(virtual i2c_responder_if peer,
                         input bit [127:0] device_udid);
  packet word_reply;
  word_reply=new();
  word_reply.data='{8'h34,8'h12};
  peer.configure_storage(2,65536,64,1,5000000.0);
  peer.arp_enabled=1;
  peer.udid=device_udid;
  peer.smb_enabled=1;
  peer.configure_smb_alias(7'h30);
  if(!peer.set_smb_command(READ_WORD,8'h10,1,word_reply))
    $fatal(1,"Invalid SMBus command setup");
  peer.serve();
endtask
```

Storage snapshots carry the effective address at the time of the access. SMBus snapshots carry the alias, and configured SMBus reads may use ticket responses on it. Storage generates its ordinary internal replies. ARA and Host Notify use their existing management routes, with the current valid primary address used for alert responses. Combined command state applies to the immediate SMBus repeated START and is discarded when switching to storage or ARP.

See [SMBus 3.3.1 ARP](https://smbus.org/specs/SMBus_3_3_1_20241020.pdf#page=48) and the [Assign Address transaction](https://smbus.org/specs/SMBus_3_3_1_20241020.pdf#page=57).

Runtime qualification remains NOT_RUN.
