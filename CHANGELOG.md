# Unreleased

Initial unverified initiator and pin monitor preview.

The SMBus and ARP responder can bound cumulative target-driven SCL holds across a message, including repeated STARTs and waits for reactive replies.

The SMBus controller can schedule extra SCL low time by phase and cap the total between acknowledgments.

The SMBus controller can detect continuous SCL low, abort the command and attempt a bounded STOP on an owned bus.

## Unreleased block API

7/10-bit addressing, byte arrays, combined write and repeated START read, ACK/NACK, stretching and arbitration loss. Verification deferred.


## Responder extension

Open-drain 7/10-bit target, repeated START, high-speed master-code recognition, clock stretching, PEC and nine-clock recovery. [Integration and limitations](spec/responder.md). Verification deferred.


## Unreleased extended profile

SMBus command transport, Host Notify, Alert Response, PEC and RC timing. See [integration notes](spec/extensions.md).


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


## Ten-bit restart association

A ten-bit read header must match the upper bits of the acknowledged prior ten-bit address. Missing lower address bytes after an acknowledged write header, mismatched prefixes and unknown SDA samples are malformed. STOP clears the remembered address.

Runtime qualification remains deferred.


## Address phase policy

The target stretches SCL during the address reply. In ticket mode a matching address emits an early request with needs_reply set. Reply code bit zero selects NACK when set. An acknowledged segment subsequently emits a separate completed observation with needs_reply clear. Filter these two event types before counting transactions. The ARP and high-speed prefix handlers keep their own policy.

See [response policy and reset behavior](spec/responder.md).


## Device discovery

[Reconcile SMBus ARP leases and support directed discovery and reset](spec/discovery.md).

## Mixed-address transactions

See [repeated START chains, per-byte stretching and NACK control](spec/combined_transfer.md).

## SMBus transactions

See [SMBus command and target integration](spec/smbus.md) for block counts, PEC, 32-bit and 64-bit operations, Host Notify, alert arbitration and ticket timing.

## Arbitration and polling

See [bounded retry of mixed I2C chains](spec/retries.md) for backoff schedules, address polling and replay restrictions.

## Managed address reservations

See [managed ARP](spec/managed_arp.md) for UDID-specific reservations, directed confirmation and recovery after interrupted assignment.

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

## High-speed retry

See [Retry mixed I2C transfers with a fresh High-speed master code](spec/hs_retry.md). Runtime qualification remains NOT_RUN.

## Combined retry with PEC

See [Retain PEC through retries of combined I2C segment lists](spec/retry_pec.md). Runtime qualification remains NOT_RUN.

## High-speed pointer and page access

See [Run I2C pointer access and page polling with High-speed signaling](spec/hs_pointer.md). Runtime qualification remains NOT_RUN.

## Storage with SMBus ARP and command routing

See [I2C storage with SMBus ARP and command routing](spec/arp_storage.md). Runtime qualification remains NOT_RUN.

## I2C reserved address services

Added General Call software reset, address programming and hardware source policies, plus Device ID selection and repeated-START readback. Added controller/UVM commands and passive decoding for both. [Integration](spec/reserved_address_services.md). Runtime qualification deferred.

## I2C START byte preamble

Added a released ninth bit and repeated START before addressed transfers, optional High-speed handoff, responder recognition, passive framing, and controller/UVM options. [Integration](spec/start_byte.md). Runtime qualification deferred.

## I2C Ultra Fast-mode

Added a push-pull UFm write-chain controller, input-only target and passive monitor, timing configuration, START byte, General Call, and UVM interfaces. [Integration](spec/ultra_fast_mode.md). Runtime qualification deferred.

## Bounded I2C bus clear

Expose pulse counts, protocol status and a reference-clock deadline for explicit bus recovery. See [bounded bus clear](spec/bounded_bus_clear.md).

## SMBus target clock-low timeout

Release the bus, invalidate open tickets and resume START detection after a continuous low interval exceeds the configured limit. See [clock-low timeout](spec/smbus_clock_timeout.md).
