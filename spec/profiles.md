# I2C · Timed SMBus, ARP discovery and named device commands

## Usage

Connect i2c_mode_clock #(HZ) as a nominal three-tick bit reference. smb_deadline bounds a transaction in simulation time and releases both lines on timeout (6). Populate manufacturer by key with operation, command and PEC choice before named_command. arp_discover prepares the bus, retrieves UDIDs and assigns addresses with PEC until NACK or pool exhaustion.

## Integration

Provide the actual inventory for silent devices. Serialize updates to the inventory while discovery is in progress.

Use sim/i2c_vip.f from the VIP root with the UVM library available. Instantiate optional interfaces explicitly. Assign one owner per driven signal and provide reset and a testbench timeout.

## Implementation

- [hdl/i2c_block.svh](../hdl/i2c_block.svh)
- [hdl/i2c_profile.sv](../hdl/i2c_profile.sv)

See [earlier extensions](extensions.md), [responder](responder.md) and [transfer tasks](block_api.md).

## Status

Design reference — SMBus 3.2 and NXP UM10204. Runtime qualification is NOT_RUN. Stimulus policies cannot serve as independent RTL DUTs.


## SMBus ARP candidate probing and address allocation

See the [advanced mode API and configuration](modes.md). Runtime qualification is deferred.


## Inventory-based SMBus ARP without candidate probes

See the [combined mode API](combinations.md). Runtime qualification is deferred.


## SMBus ARP responder with UDID arbitration

See the [peer and monitor API](peer_modes.md). Runtime qualification is deferred.

## SMBus transactions

See [SMBus command and target integration](smbus.md) for block counts, PEC, 32-bit and 64-bit operations, Host Notify, alert arbitration and ticket timing.
