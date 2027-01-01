# SMBus ARP discovery

Enable arp_enabled on each responder and supply a distinct udid. Wire the open-drain signals with pull-ups. Configure arp_valid and address together for a previously addressed device.

* arp_inventory accepts a permission bitmap, an exclusion bitmap and a per-transaction deadline. Exclusions take precedence. Keep managed leases out of the exclusion bitmap unless another owner has claimed their addresses. No Quick Write probe is sent.
* For each general Get UDID, reuse a permitted lease for that identity, then prefer its reported free address, then the lowest free candidate. Assign Address updates the map only after the PEC transaction succeeds. Assigned entries survive a later failure. Reservations for absent targets persist until the harness explicitly releases them through leased.delete(address) after removal.
* Status 8 reports a lack of usable addresses. Status 9 reports a repeated UDID within one pass. Electrically indistinguishable devices can respond together. The final general query differentiates a full pool with no more replies from a pending unassigned target. Transport errors retain the SMBus service status.
* arp_directed(dest,reset_device,budget,uid,status) selects Get UDID or Reset Device with PEC at the ARP address. A directed read also works after resolution and leaves the flags unchanged. A directed reset does not release controller leases.

See [SMBus 3.3.1](https://smbus.org/specs/SMBus_3_3_1_20241020.pdf), section 6.6.3.

## Address lifecycle across reset

Use one addressing profile per ARP responder. General and directed Reset Device clear Address Resolved (AR) and the pending read selection after a valid PEC. These commands leave core storage and its pointer intact. The responder's `rst_n` models a power-on reset for ARP.

| Addressing profile | Reset Device command | Power-on reset |
| --- | --- | --- |
| Volatile address | Clear Address Valid (AV) | Clear AV |
| `arp_persistent` (PTA) | Keep current address and AV | Reload the last stored address and AV |
| `arp_has_default` (DTA) | Restore `arp_default_addr` and set AV | Restore `arp_default_addr` and set AV |
| Fixed address | Retain the address | Retain the address |

For a PTA, the initial `arp_valid` and `address` values seed the simulated nonvolatile storage. A successful Assign Address updates this storage, including AV. A temporary I2C General Call hardware address update affects only the active address. The simulated storage survives `rst_n` within the same interface instance. To start a simulation with an already addressed volatile or DTA responder, set `arp_valid` and `address` before `serve()`. A later `rst_n` assertion applies the selected profile's power-on rules.

`arp_random_id` generates the low 32 UDID bits on power-on for a volatile responder and regenerates them on a valid Reset Device command. Power-on preserves the DTA UDID. The fixed and PTA profiles require a stable UDID.

[SMBus 3.3.1, Table 9](https://smbus.org/specs/SMBus_3_3_1_20241020.pdf#page=53) · [General Reset Device](https://smbus.org/specs/SMBus_3_3_1_20241020.pdf#page=55) · [Directed Reset Device](https://smbus.org/specs/SMBus_3_3_1_20241020.pdf#page=59)

## Collisions at the assigned address

An ARP responder detects a collision when it releases SDA for a `1` data bit but samples `0` during a read at its assigned address. It stops driving the rest of the response, records status 3 and increments `arp_read_collisions`. With `arp_random_id`, it regenerates the low 32 UDID bits at that point. This applies to ordinary replies, register storage reads and SMBus service reads, including count and PEC bytes. General Get UDID arbitration follows its own collision rules.

To enable automatic Host Notify, call `configure_arp_collision_notify(bus, bus_free, budget)` before `serve()`. Connect `bus` to a dedicated `i2c_if` open-drain controller port on the same wires and reset, and configure its clock timing. Use a bus-free interval for the selected SMBus speed and a deadline long enough to send Host Notify. The responder waits for STOP and the bus-free interval before one notification attempt using the colliding address and a zero data word. Prepare to ARP cancels a pending notification. Read `arp_notify_attempts` and `arp_notify_status` for the attempt count and latest result. The existing manual notification API can be used for power-up notifications or a failed attempt.

[SMBus 3.3.1, random number requirements](https://smbus.org/specs/SMBus_3_3_1_20241020.pdf#page=53) · [Notify ARP Controller](https://smbus.org/specs/SMBus_3_3_1_20241020.pdf#page=60)

## Fixed-address devices

Set the UDID with capability bits 127:126 equal to zero, then call `configure_fixed_arp(address, discoverable)` before `serve()`. A discoverable fixed device participates in general ARP and acknowledges Assign Address at its existing address. An assignment requesting a different address is rejected. Set `discoverable=0` to enable directed Get UDID only. Fixed devices retain the address across resets. Devices using the existing assignable profile should set the UDID capability bits to their actual address type.

Discovery keeps a fixed device at its reported address when Get UDID identifies it as fixed and returns a valid address. This acknowledgement does not consume a free-pool entry. For managed and inventory discovery, include each fixed device to be enumerated in `allowed` and keep occupied or conflicting addresses excluded. A known fixed UDID can reserve its address in the managed policy so a dynamic device discovered earlier cannot claim it. A fixed address that conflicts with a policy, lease or pending assignment returns status 10.

[SMBus 3.3.1, Table 11 device categories](https://smbus.org/specs/SMBus_3_3_1_20241020.pdf#page=55) · [ARP Controller address selection](https://smbus.org/specs/SMBus_3_3_1_20241020.pdf#page=61)

## SMBus Enumerator

Use `arp_enumerate(budget, devices, stopped_uid, stopped_address, status)` or `i2c_arp_enumerate_seq` for a controller that has permission to enumerate existing addresses. It sends Prepare to ARP, collects general Get UDID responses, sends Assign Address with each unchanged reported address, and confirms the identity through directed Get UDID. The acknowledgement lets the device leave general arbitration. The Enumerator leaves the controller's managed lease and pending assignment tables intact.

The device map contains entries confirmed before completion or failure. Status 12 means the next device reported no valid address and needs the ARP Controller. The Enumerator stops at that device and returns its UDID. Status 9 reports a repeated UDID, 10 an address conflict or pending managed assignment, and 11 a directed readback mismatch. The stop fields retain the reported address and UDID when both are available. A general Get UDID NACK completes the pass. Use a single owner of ARP traffic and a per-transaction budget appropriate for the bus.

[SMBus 3.3.1, Enumerator command permissions](https://smbus.org/specs/SMBus_3_3_1_20241020.pdf#page=54)

## Example

~~~systemverilog
task automatic inventory_bus(virtual i2c_if bus);
  bit [127:0] allowed,occupied,uid,devices[bit [6:0]];
  int unsigned status;
  allowed='0; occupied='0;
  allowed[39:32]='1; occupied[33]=1;
  bus.arp_inventory(allowed,occupied,10ms,devices,status);
  if(status) return;
  foreach(devices[a]) begin
    bus.arp_directed(a,0,10ms,uid,status);
    if(status) return;
    $display("Address %h UDID %h",a,uid);
  end
endtask
~~~

UVM sequences include i2c_arp_directed_seq. Runtime qualification is pending.

## Managed address reservations

See [managed ARP](managed_arp.md) for UDID-specific reservations, directed confirmation and recovery after interrupted assignment.

## Storage with SMBus ARP and command routing

See [I2C storage with SMBus ARP and command routing](arp_storage.md). Runtime qualification remains NOT_RUN.
