# I2C · Inventory-based SMBus ARP without candidate probes

## Usage

Call arp_inventory with allowed and occupied bitmaps indexed by seven-bit address. Existing leases remain reserved across discovery attempts. Only clear leased after devices have relinquished their addresses. This path talks directly to the ARP address without Quick Write probes. Use arp_allocate only with Quick Write compatible candidates.

## Integration

Provide the actual inventory for silent devices. Serialize updates to the inventory while discovery is in progress.

Use sim/i2c_vip.f from the VIP root with the UVM library available. Instantiate optional interfaces explicitly. Assign one owner per driven signal and provide reset and a testbench timeout.

## Implementation

- [hdl/i2c_block.svh](../hdl/i2c_block.svh)

See [advanced modes](modes.md), [profile API](profiles.md), [earlier extensions](extensions.md), [responder](responder.md) and [transfer tasks](block_api.md).

## Status

Design reference — SMBus 3.2 and NXP UM10204. Runtime qualification is NOT_RUN. Stimulus policies cannot serve as independent RTL DUTs.


## SMBus ARP responder with UDID arbitration

See the [peer and monitor API](peer_modes.md). Runtime qualification is deferred.

## Mixed-address transactions

See [repeated START chains, per-byte stretching and NACK control](combined_transfer.md).

## Arbitration and polling

See [bounded retry of mixed I2C chains](retries.md) for backoff schedules, address polling and replay restrictions.

## Managed address reservations

See [managed ARP](managed_arp.md) for UDID-specific reservations, directed confirmation and recovery after interrupted assignment.

## Pointer-based target

See [register and EEPROM policies](pointer_target.md) for immediate writes, repeated START reads, page programming and ACK polling.

## Controller pointer transfers

See [controller API and sequence](pointer_controller.md) for pointer byte order, write handling and repeated START reads.

## Passive SMBus

See [Reconstruct registered SMBus commands and PEC from passive I2C segments](passive_smbus.md). Runtime qualification remains NOT_RUN.

## Scripted packet error checking

See [Carry SMBus PEC across scripted repeated START segments](combined_pec.md). Runtime qualification remains NOT_RUN.

## High-speed combined transfers

See [Run I2C high speed master codes and repeated START transfers in one window](hs_combined.md). Runtime qualification remains NOT_RUN.

## High-speed retry

See [Retry mixed I2C transfers with a fresh High-speed master code](hs_retry.md). Runtime qualification remains NOT_RUN.

## Combined retry with PEC

See [Retain PEC through retries of combined I2C segment lists](retry_pec.md). Runtime qualification remains NOT_RUN.

## High-speed pointer and page access

See [Run I2C pointer access and page polling with High-speed signaling](hs_pointer.md). Runtime qualification remains NOT_RUN.

## Storage with SMBus ARP and command routing

See [I2C storage with SMBus ARP and command routing](arp_storage.md). Runtime qualification remains NOT_RUN.
