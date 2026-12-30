# I2C block API

7/10-bit addressing, byte arrays, combined write and repeated START read, ACK/NACK, stretching and arbitration loss. Reference profile — NXP UM10204.

Create a i2c_seq and assign transaction = i2c_item::type_id::create("request") on that sequence. Set transaction.extended_mode to 1. Fill transaction.words and optional masks using push_back before starting on the active sequencer. Each entry is a 32-bit four-state value. Set the scalar options explicitly as needed. These options are independent of the original single-request fields.

Write prefix followed by read_count placeholders. Reads replace the trailing entries. Use an empty queue for an address probe. A combined access uses a repeated START. An external pull-up and resolved open-drain wiring are required.

| Transaction field | Initial value |
|---|---|
| opt_addr | 32 |
| opt_ten_bit | 0 |
| opt_read_count | 0 |

Status 0 indicates task completion, 1 rejects an invalid option or length, 2 reports a bus or frame error, 3 reports busy or arbitration loss, and 4 reports reset or watchdog expiry. Inspect responses and words after the sequence finishes. A partial result following reset is invalid. Increase cfg.max_cycles for long transfers.

The initial single-role scope is extended below. This is an unqualified source extension. Pin samples are available through monitor.samples. They do not constitute a protocol decoder or compliance evidence.


## Updated scope

Addressed target, stretch, repeated START, recovery, HS prefix and PEC. Use clear_bus before a transaction. hs_prefix emits the reserved code and releases both lines before a repeated START. Change the clock externally. The responder PEC utility takes bytes including address phases.

Provide the actual inventory for silent devices. Serialize updates to the inventory while discovery is in progress. See [responder usage](responder.md).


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

## Mixed-address transactions

See [repeated START chains, per-byte stretching and NACK control](combined_transfer.md).

## SMBus transactions

See [SMBus command and target integration](smbus.md) for block counts, PEC, 32-bit and 64-bit operations, Host Notify, alert arbitration and ticket timing.
