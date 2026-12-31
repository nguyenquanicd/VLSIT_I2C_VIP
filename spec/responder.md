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

Use i2c_responder_pkg::packet for exchanges. The fields data, mask and side are 32-bit queues. Transfer ownership after posting. The default next_reply policy consumes a preloaded bus.replies entry or returns an empty zero-delay packet. Set blocking_reply only when a policy is ready to supply packets before their deadline. Queue enough bytes for each read. After exhausting its data the responder releases SDA. A reset cancels the in-flight task. Legacy queue contents persist by default. Set flush_on_reset to discard stale policy entries.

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


## Address phase policy

The target stretches SCL during the address reply. In ticket mode a matching address emits an early request with needs_reply set. Reply code bit zero selects NACK when set. An acknowledged segment subsequently emits a separate completed observation with needs_reply clear. Filter these two event types before counting transactions. The ARP and high-speed prefix handlers keep their own policy.

Set bus.ticket_mode before starting serve. The default is FIFO. When ticket mode is enabled, respond once to each published packet whose needs_reply flag is set. Use the original handle delivered through peer.observed or bus.requests. Keep all published packets read-only. A missing reply waits until reset. A response submitted with post cannot resolve a ticket.

~~~systemverilog
// In a subscriber with access to peer and the observed request q
i2c_responder_pkg::packet r = new();
r.data.push_back(32'h12);
if (q.needs_reply && !peer.reply_to(q,r))
  $warning("Stale or duplicate request");
~~~

reply_to returns zero for a foreign, duplicate, stale or unissued handle. It copies an accepted response before returning. Reset revokes outstanding tickets and their answers even when legacy queues persist. Direct interfaces provide the same reply_to function.

### Reset and ownership

Each observation is a packet snapshot with a monotonically increasing ticket and the current reset epoch. The UVM post method copies its argument. Configure flush_on_reset before service to discard pending requests and queued responses at an asserted reset during service. This includes any keyed policies, AXI read replies, UART mirror or USB endpoint queues present in this interface. Configuration tables and mapped storage remain separate. The default retains queued traffic. Direct users can call discard_queued while service is quiescent. Runtime qualification remains deferred.


## Device discovery

[Reconcile SMBus ARP leases and support directed discovery and reset](discovery.md).

## Mixed-address transactions

See [repeated START chains, per-byte stretching and NACK control](combined_transfer.md).

## SMBus transactions

See [SMBus command and target integration](smbus.md) for block counts, PEC, 32-bit and 64-bit operations, Host Notify, alert arbitration and ticket timing.

## Arbitration and polling

See [bounded retry of mixed I2C chains](retries.md) for backoff schedules, address polling and replay restrictions.

## Pointer-based target

See [register and EEPROM policies](pointer_target.md) for immediate writes, repeated START reads, page programming and ACK polling.

## High-speed combined transfers

See [Run I2C high speed master codes and repeated START transfers in one window](hs_combined.md). Runtime qualification remains NOT_RUN.
