# I2C responder

Open-drain 7/10-bit target, repeated START, high-speed master-code recognition, clock stretching, PEC and nine-clock recovery.

## Connection

Compile sim/i2c_vip.f with UVM. Use i2c_responder_if on the peer side and connect external pins by name. clk is the reference clock and rst_n is asynchronous active low. The i2c_responder component in i2c_vip_pkg is a separate active component. Do not attach another active driver to its outputs. For non-default interface parameters, call serve directly from the testbench instead of using the default-width component.

~~~systemverilog
// In the build phase of an environment that owns a virtual interface named bus
uvm_config_db #(virtual i2c_responder_if)::set(this,"peer","vif",bus);
peer = i2c_vip_pkg::i2c_responder::type_id::create("peer",this);
~~~

Declare peer as i2c_vip_pkg::i2c_responder. The enclosing test owns phase objections. In UVM, subscribe to peer.observed. In direct mode, fork bus.serve() once and consume bus.requests directly. Do not use both consumers concurrently.

## Response policy

Use i2c_responder_pkg::packet for exchanges. The fields data, mask and side are 32-bit queues. Transfer ownership after posting. The default next_reply policy consumes a preloaded bus.replies entry or returns an empty zero-delay packet. Set blocking_reply only when a policy is ready to supply packets before their deadline. Missing data reads as zero. A reset cancels the in-flight task. Queue contents persist across reset so the testbench must remove stale policy entries before deassertion.

Use externally resolved pins. The reference clock must exceed bus frequency. Preload a response per address phase. Call pec with the complete byte stream including addresses. Call recover_bus only when service is stopped.

## Limits

Provide the actual inventory for silent devices. Serialize updates to the inventory while discovery is in progress. See [extension API](extensions.md) for details. No qualification results.

## Companion API

Use clear_bus before a transaction. hs_prefix emits the reserved code and releases both lines before a repeated START. Change the clock externally. The responder PEC utility takes bytes including address phases.

Use standalone interface tasks only with the corresponding driver quiescent, reset released and an external timeout. Do not run a second service loop on the same pins.


## Extended profile

[SMBus command transport, Host Notify, Alert Response, PEC and RC timing](extensions.md). The extended profile documents optional modes beyond the baseline above. Verification is deferred.


## Timed SMBus, ARP discovery and named device commands

See the [profile API and configuration](profiles.md). Runtime qualification is deferred.


## SMBus ARP candidate probing and address allocation

See the [advanced mode API and configuration](modes.md). Runtime qualification is deferred.


## Inventory-based SMBus ARP without candidate probes

See the [combined mode API](combinations.md). Runtime qualification is deferred.


## SMBus ARP responder with UDID arbitration

See the [peer and monitor API](peer_modes.md). Runtime qualification is deferred.
