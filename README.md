# I2C · i2c_vip

**Development preview · NOT_RUN · no approved gates**

7/10-bit addressing, byte arrays, combined write and repeated START read, ACK/NACK, stretching and arbitration loss. See [current limits](spec/responder.md).

[Draft contract](spec/i2c_vip_spec.md) · [Interface and transfer task](hdl/i2c_if.sv) · [Active example](examples/quickstart/i2c_quickstart.sv) · [Passive example](examples/passive/i2c_passive.sv)

Compile UVM first and expose its macro headers. From this root use sim/quickstart.f or sim/passive.f. From an external directory use `python /path/to/sim/run.py quickstart vlog -sv +incdir+/path/to/uvm/src` with UVM mapped. Instantiate i2c_if(clk,rst_n) in your top, connect the peer pins, create the example environment in your test and set its virtual interface using the vif key. The active example issues one default request. The passive environment relies on the enclosing test for phase duration.

The sample stream is agent.monitor.samples. The item test checks constructor defaults only. No simulation, interoperability, coverage closure or release claim.

[Checker](hdl/i2c_checker.sv) · [Preview configuration](spec/vip_config.json) · [Parent catalog](https://github.com/nguyenquanicd/VLSIT_OPEN_VIP_CORE)

The preview configuration documents the source interface. It has not been approved as a flow input. The self-test covers item construction only. The shared base snapshot comes from VLSIT_ASIC_VIP_DESIGN_AI_FLOW d27f1da35e6d.

## Extended transfers

[Block API, protocol options and limitations](spec/block_api.md) · Development source, verification deferred.


## Responder extension

Open-drain 7/10-bit target, repeated START, high-speed master-code recognition, clock stretching, PEC and nine-clock recovery. [Integration and limitations](spec/responder.md). Verification deferred.


Use clear_bus before a transaction. hs_prefix emits the reserved code and releases both lines before a repeated START. Change the clock externally. The responder PEC utility takes bytes including address phases.

**Current limits** — Provide the actual inventory for silent devices. Serialize updates to the inventory while discovery is in progress.


## Extended profile

[SMBus command transport, Host Notify, Alert Response, PEC and RC timing](spec/extensions.md). The extended profile documents optional modes beyond the baseline above. Verification is deferred.


## Timed SMBus, ARP discovery and named device commands

See the [profile API and configuration](spec/profiles.md). Runtime qualification is deferred.


## SMBus ARP candidate probing and address allocation

See the [advanced mode API and configuration](spec/modes.md). Runtime qualification is deferred.


## Inventory-based SMBus ARP without candidate probes

See the [combined mode API](spec/combinations.md). Runtime qualification is deferred.


## SMBus ARP responder with UDID arbitration

See the [peer and monitor API](spec/peer_modes.md). Runtime qualification is deferred.


## START, repeated START and 10-bit segments

See the [decoded transfer API](spec/monitor.md). Clone any published transaction before retaining or modifying it. Runtime qualification is deferred.


## Constrained stimulus and functional coverage

See [sequence classes and monitor coverage](spec/stimulus.md). Runtime qualification remains deferred.


## Sequenced operations

See [multi-step UVM operations](spec/services.md) for command fields and an example.


## Device discovery

[Reconcile SMBus ARP leases and support directed discovery and reset](spec/discovery.md).

## Mixed-address transactions

See [repeated START chains, per-byte stretching and NACK control](spec/combined_transfer.md).

## SMBus transactions

See [SMBus command and target integration](spec/smbus.md) for block counts, PEC, 32-bit and 64-bit operations, Host Notify, alert arbitration and ticket timing.
See [SMBus suspend and resume](spec/smbus_suspend.md) for optional SMBSUS# sequencing and wake on START.

## Arbitration and polling

See [bounded retry of mixed I2C chains](spec/retries.md) for backoff schedules, address polling and replay restrictions.

## Managed address reservations

See [managed ARP](spec/managed_arp.md) for UDID-specific reservations, directed confirmation and recovery after interrupted assignment.

## Base pin checks

See the [property inventory](spec/pin_checks.md) for strict_pins configuration, signal assumptions and runtime status.

## Pointer-based target

See [register and EEPROM policies](spec/pointer_target.md) for immediate writes, repeated START reads, page programming and ACK polling.

## Controller pointer transfers

See [controller API and sequence](spec/pointer_controller.md) for pointer byte order, write handling and repeated START reads.

## Passive SMBus

See [Reconstruct registered SMBus commands and PEC from passive I2C segments](spec/passive_smbus.md). Runtime qualification remains NOT_RUN.

## Scripted packet error checking

See [Carry SMBus PEC across scripted repeated START segments](spec/combined_pec.md). Runtime qualification remains NOT_RUN.

## High-speed combined transfers

See [Run I2C high speed master codes and repeated START transfers in one window](spec/hs_combined.md). Runtime qualification remains NOT_RUN.

The [mixed-speed bridge](spec/hs_bridge.md) connects an Hs controller to separate High-speed and Standard/Fast bus segments.

## High-speed retry

See [Retry mixed I2C transfers with a fresh High-speed master code](spec/hs_retry.md). Runtime qualification remains NOT_RUN.

## Combined retry with PEC

See [Retain PEC through retries of combined I2C segment lists](spec/retry_pec.md). Runtime qualification remains NOT_RUN.

## High-speed pointer and page access

See [Run I2C pointer access and page polling with High-speed signaling](spec/hs_pointer.md). Runtime qualification remains NOT_RUN.

## Storage with SMBus ARP and command routing

See [I2C storage with SMBus ARP and command routing](spec/arp_storage.md). Runtime qualification remains NOT_RUN.
