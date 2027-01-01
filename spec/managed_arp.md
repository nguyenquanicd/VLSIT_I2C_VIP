# SMBus ARP reservations and recovery

Use arp_managed for a changing device population with stable unique UDIDs. Configure responders as described in [discovery](discovery.md). Budget each transaction separately and allow the UVM watchdog to cover Prepare, general queries, assignments, directed confirmations and the final query. Give one controller exclusive ownership of discovery, lease maintenance and topology updates.

## Inputs

Supply allowed and occupied bitmaps indexed by 7-bit address. Mark all unavailable addresses including silent devices in occupied. Existing managed leases belong in the controller lease table. Do not mark their addresses occupied if their owners should keep them. Reserve addresses for specific UDIDs in reservations[address]. Supply this policy on every managed pass, including passes where the reserved device is absent. Use one permitted address per UDID. A lease owned by another device blocks the reservation. A zero transaction budget or invalid policy stops before Prepare.

An outstanding assignment takes priority over a new reservation. A conflicting change requires reconciliation. Otherwise the controller selects the reserved slot, then an available lease for that identity, then its reported free address, then the lowest free slot. A missing reserved device cannot lose its slot to an earlier arbitration winner. The assignment and directed confirmation use PEC at the ARP address. The controller issues no Quick Writes.

## Persistent state

Before sending Assign Address the controller records the new address in arp_pending. A failed transfer, timeout, mismatched response or UVM cancellation leaves that entry in place. Existing leases remain protected until directed Get UDID confirms the expected identity. A successful confirmation removes earlier leases for the same identity and publishes the new lease. A later failure preserves earlier confirmed devices.

* assigned contains this pass's confirmed assignments. pending snapshots the persistent journal on normal task return. missing is indexed by reserved address. Only interpret missing as nonparticipation after a successful pass. A silent device may still be physically present.
* After a driver abort inspect the interface journal directly. Task output copying may have been interrupted. Use arp_reconcile(addr,budget,observed,status) for one directed query without Prepare or reassignment. A match commits the lease. A NACK, mismatch or timeout keeps the journal entry. Another managed pass can retry the original assignment.
* After independent confirmation that a device has been removed, call arp_release(addr,expected_uid,status) for each obsolete address and update the caller's reservation table. This local operation checks ownership before deleting a lease or pending entry. A directed reset alone does not release a slot. A random UDID change needs explicit management of the old identity.
* Use one allocation policy per bus. Older raw pool operations exclude pending destinations but rely on caller-supplied free pools for confirmed leases and reservations. Avoid mixing them with managed discovery.

The [SMBus service](smbus.md) transport statuses apply. Status 8 indicates exhaustion and 9 a repeated UDID. Status 10 indicates conflicting ownership, an incompatible pending allocation or a missing entry for release or reconciliation. Status 11 indicates a directed identity mismatch. A successful pass can still leave journal entries for absent devices.

## Notify ARP Controller

Use `i2c_if.notify_arp_controller(source,budget,status)` or `i2c_notify_arp_controller_seq` to model a device requesting address resolution after power-up or a collision. Drive the request from the device-side controller interface, with the reporting address selected by the bench. The helper sends SMBus Host Notify to host address 08h with a zero 16-bit data word and no PEC, using the existing arbitration and timeout path. The responder can also send it automatically after a [collision at its assigned address](discovery.md#collisions-at-the-assigned-address).

Enable `smb_enabled`, `smb_host_notify`, and `smb_arp_notify_enable` on the host responder. It records a valid zero-data notification after STOP. Call `take_arp_notifications(sources,count)` to consume the accumulated requests. The bitmap coalesces duplicate sources and the count includes repeats. A nonzero Host Notify data word remains ordinary Host Notify traffic. The host can then run `arp_managed` using its usual reservation policy. The reported address triggers discovery and is not itself a confirmed lease.

The passive `arp_observed` stream emits a `NOTIFY_CONTROLLER` record for the same wire format. A passive notification carries the reporting address and does not contain a UDID.

[SMBus 3.3.1, Notify ARP Controller](https://smbus.org/specs/SMBus_3_3_1_20241020.pdf#page=60)

## UVM example

Address 21h is excluded. Address 26h is reserved for the supplied UDID. Recovery sequences are i2c_arp_reconcile_seq and i2c_arp_release_seq.

~~~systemverilog
  import i2c_vip_pkg::*;
  task automatic refresh(i2c_agent agent, bit [127:0] uid);
    i2c_arp_managed_seq s=new();
    s.command.p_allowed[39:32]='1;
    s.command.p_occupied[33]=1;
    s.command.p_reservations[7'h26]=uid;
    s.command.p_budget=10ms;
    s.start(agent.sequencer);
    if(s.command.aborted) return;
    foreach(s.command.p_assigned[a])
      $display("Confirmed address %h UDID %h",a,s.command.p_assigned[a]);
    foreach(s.command.p_pending[a])
      $display("Unconfirmed address %h UDID %h",a,s.command.p_pending[a]);
    if(!s.command.p_status && s.command.p_missing[7'h26])
      $display("Reserved device did not participate");
  endtask
~~~

Runtime qualification remains deferred.
