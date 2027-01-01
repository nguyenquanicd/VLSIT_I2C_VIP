# SMBus ARP discovery

Enable arp_enabled on each responder and supply a distinct udid. Wire the open-drain signals with pull-ups. Configure arp_valid and address together for a previously addressed device.

* arp_inventory accepts a permission bitmap, an exclusion bitmap and a per-transaction deadline. Exclusions take precedence. Keep managed leases out of the exclusion bitmap unless another owner has claimed their addresses. No Quick Write probe is sent.
* For each general Get UDID, reuse a permitted lease for that identity, then prefer its reported free address, then the lowest free candidate. Assign Address updates the map only after the PEC transaction succeeds. Assigned entries survive a later failure. Reservations for absent targets persist until the harness explicitly releases them through leased.delete(address) after removal.
* Status 8 reports a lack of usable addresses. Status 9 reports a repeated UDID within one pass. Electrically indistinguishable devices can respond together. The final general query differentiates a full pool with no more replies from a pending unassigned target. Transport errors retain the SMBus service status.
* arp_directed(dest,reset_device,budget,uid,status) selects Get UDID or Reset Device with PEC at the ARP address. A directed read also works after resolution and leaves the flags unchanged. The reset clears resolution. Set arp_persistent for address retention or arp_has_default with arp_default_addr to restore a default address. The default address takes precedence. Enable arp_random_id only for devices with a random low 32-bit field. A directed reset does not release controller leases.

See [SMBus 3.3.1](https://smbus.org/specs/SMBus_3_3_1_20241020.pdf), section 6.6.3.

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
