# I2C · SMBus ARP candidate probing and address allocation

## Usage

arp_allocate accepts a list of candidate addresses and a transaction time budget. It filters duplicates and reserved values, probes with Quick Write and passes NACK candidates to arp_discover. Status 8 means no free candidate. Serialize discovery against changes to bus membership.

## Integration

Provide the actual inventory for silent devices. Serialize updates to the inventory while discovery is in progress.

Use sim/i2c_vip.f from the VIP root with the UVM library available. Instantiate optional interfaces explicitly. Assign one owner per driven signal and provide reset and a testbench timeout.

## Implementation

- [hdl/i2c_block.svh](../hdl/i2c_block.svh)

See [profile API](profiles.md), [earlier extensions](extensions.md), [responder](responder.md) and [transfer tasks](block_api.md).

## Status

Design reference — SMBus 3.2 and NXP UM10204. Runtime qualification is NOT_RUN. Stimulus policies cannot serve as independent RTL DUTs.


## Inventory-based SMBus ARP without candidate probes

See the [combined mode API](combinations.md). Runtime qualification is deferred.


## SMBus ARP responder with UDID arbitration

See the [peer and monitor API](peer_modes.md). Runtime qualification is deferred.

## Ultra Fast-mode

See [UFm push-pull controller, receive-only target and passive capture](ultra_fast_mode.md).
