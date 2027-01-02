// SPDX-License-Identifier: Apache-2.0
module i2c_hs_bridge #(
  parameter time FS_RECOVERY_LOW = 1us
) (
  input wire rst_n,
  inout wire hs_scl,
  inout wire hs_sda,
  inout wire fs_scl,
  inout wire fs_sda,
  output wire clock_connected,
  output wire data_connected,
  output wire fs_sda_held
);
  timeunit 1ps;
  timeprecision 1ps;

  typedef enum {
    IDLE, PREFIX, SKIP_PREFIX, START_BYTE_NACK, START_BYTE_BOUNDARY,
    MASTER_CODE_NACK, DATA_SEPARATED, ISOLATED, WAIT_CLOCK_JOIN, RELEASE_DATA
  } bridge_state_t;

  bridge_state_t state = IDLE;
  logic previous_hs_scl = 1'bx;
  logic previous_hs_sda = 1'bx;
  logic [7:0] prefix_byte;
  int unsigned prefix_bits;
  bit after_start_byte;
  wire recover;

  assign clock_connected = (state != ISOLATED && state != WAIT_CLOCK_JOIN);
  assign data_connected = clock_connected && state != DATA_SEPARATED && state != RELEASE_DATA;
  // Disconnect the data switch before the clamp starts driving the F/S bus.
  assign #(1ps, 0) fs_sda_held =
    (state == DATA_SEPARATED || state == ISOLATED || state == WAIT_CLOCK_JOIN);
  assign fs_sda = fs_sda_held ? 1'b0 : 1'bz;
  assign #(FS_RECOVERY_LOW, 0) recover = !clock_connected && (fs_scl === 1'b0);

  tranif1 clock_switch(hs_scl, fs_scl, clock_connected);
  tranif1 data_switch(hs_sda, fs_sda, data_connected);

  always @(rst_n or hs_scl or hs_sda or fs_scl or fs_sda or recover) begin : observe_bus
    bit start_seen, stop_seen, clock_rise, clock_fall;

    start_seen = previous_hs_scl === 1'b1 && hs_scl === 1'b1 &&
                 previous_hs_sda === 1'b1 && hs_sda === 1'b0;
    stop_seen = previous_hs_scl === 1'b1 && hs_scl === 1'b1 &&
                previous_hs_sda === 1'b0 && hs_sda === 1'b1;
    clock_rise = previous_hs_scl === 1'b0 && hs_scl === 1'b1;
    clock_fall = previous_hs_scl === 1'b1 && hs_scl === 1'b0;
    previous_hs_scl = hs_scl;
    previous_hs_sda = hs_sda;

    if (rst_n !== 1'b1 || recover === 1'b1) begin
      state = IDLE;
    end else begin
      case (state)
        IDLE, START_BYTE_BOUNDARY: begin
          if (start_seen) begin
            prefix_byte = '0;
            prefix_bits = 0;
            after_start_byte = state == START_BYTE_BOUNDARY;
            state = PREFIX;
          end else if (stop_seen) begin
            state = IDLE;
          end else if (state == START_BYTE_BOUNDARY && clock_fall) begin
            state = SKIP_PREFIX;
          end
        end
        PREFIX: begin
          if (stop_seen) begin
            state = IDLE;
          end else if (start_seen) begin
            state = SKIP_PREFIX;
          end else if (clock_rise) begin
            if (prefix_bits < 8) begin
              prefix_byte = {prefix_byte[6:0], hs_sda};
              prefix_bits++;
            end else if (hs_sda === 1'b1 && prefix_byte === 8'h01 && !after_start_byte) begin
              state = START_BYTE_NACK;
            end else if (hs_sda === 1'b1 && prefix_byte[7:3] === 5'b00001 &&
                         !$isunknown(prefix_byte[2:0])) begin
              state = MASTER_CODE_NACK;
            end else begin
              state = SKIP_PREFIX;
            end
          end
        end
        SKIP_PREFIX: if (stop_seen) state = IDLE;
        START_BYTE_NACK: begin
          if (stop_seen) state = IDLE;
          else if (clock_fall) state = START_BYTE_BOUNDARY;
        end
        MASTER_CODE_NACK: begin
          if (stop_seen) state = IDLE;
          else if (clock_fall) state = DATA_SEPARATED;
        end
        DATA_SEPARATED: begin
          if (hs_scl === 1'b1 && fs_scl === 1'b1) state = ISOLATED;
        end
        ISOLATED: begin
          if (stop_seen) begin
            if (fs_scl === 1'b1) state = RELEASE_DATA;
            else state = WAIT_CLOCK_JOIN;
          end
        end
        WAIT_CLOCK_JOIN: begin
          if (hs_scl === 1'b1 && fs_scl === 1'b1) state = RELEASE_DATA;
        end
        RELEASE_DATA: begin
          if ({hs_scl, fs_scl, hs_sda, fs_sda} === 4'b1111) state = IDLE;
        end
        default: state = IDLE;
      endcase
    end
  end
endmodule
