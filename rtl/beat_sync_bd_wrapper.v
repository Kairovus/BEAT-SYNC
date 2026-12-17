// Verilog-2001 Vivado IP Integrator wrapper for beat_sync_core (VHDL-2008).
// Exposes standard AXI4-Lite slave (S_AXI), synchronous BRAM Port-B interface
// (BRAM_CHART, 32-bit byte-addressed), 50 MHz system clock, and 74.25 MHz pixel clock.
module beat_sync_bd_wrapper #(
    parameter integer CLK_HZ         = 50000000,
    parameter integer SAMPLE_RATE_HZ = 48000,
    parameter integer DEBOUNCE_MS    = 5
) (
    (* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 s_axi_aclk CLK" *)
    (* X_INTERFACE_PARAMETER = "ASSOCIATED_BUSIF S_AXI, ASSOCIATED_RESET s_axi_aresetn, FREQ_HZ 50000000" *)
    input  wire        s_axi_aclk,
    (* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 s_axi_aresetn RST" *)
    (* X_INTERFACE_PARAMETER = "POLARITY ACTIVE_LOW" *)
    input  wire        s_axi_aresetn,

    (* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 pixel_clk_i CLK" *)
    (* X_INTERFACE_PARAMETER = "ASSOCIATED_RESET pixel_rst_i, FREQ_HZ 74250000" *)
    input  wire        pixel_clk_i,
    (* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 pixel_rst_i RST" *)
    (* X_INTERFACE_PARAMETER = "POLARITY ACTIVE_HIGH" *)
    input  wire        pixel_rst_i,

    // AXI4-Lite slave interface (256-byte register aperture)
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI AWADDR" *)
    (* X_INTERFACE_PARAMETER = "PROTOCOL AXI4LITE, DATA_WIDTH 32, ADDR_WIDTH 8, FREQ_HZ 50000000, HAS_BRESP 1, HAS_RRESP 1, HAS_WSTRB 1" *)
    input  wire [7:0]  s_axi_awaddr,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI AWVALID" *)
    input  wire        s_axi_awvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI AWREADY" *)
    output wire        s_axi_awready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI WDATA" *)
    input  wire [31:0] s_axi_wdata,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI WSTRB" *)
    input  wire [3:0]  s_axi_wstrb,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI WVALID" *)
    input  wire        s_axi_wvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI WREADY" *)
    output wire        s_axi_wready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI BRESP" *)
    output wire [1:0]  s_axi_bresp,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI BVALID" *)
    output wire        s_axi_bvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI BREADY" *)
    input  wire        s_axi_bready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI ARADDR" *)
    input  wire [7:0]  s_axi_araddr,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI ARVALID" *)
    input  wire        s_axi_arvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI ARREADY" *)
    output wire        s_axi_arready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI RDATA" *)
    output wire [31:0] s_axi_rdata,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI RRESP" *)
    output wire [1:0]  s_axi_rresp,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI RVALID" *)
    output wire        s_axi_rvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI RREADY" *)
    input  wire        s_axi_rready,

    // Chart BRAM Port-B (connects directly to BMG in BRAM Controller mode)
    (* X_INTERFACE_INFO = "xilinx.com:interface:bram:1.0 BRAM_CHART CLK" *)
    (* X_INTERFACE_PARAMETER = "MASTER_TYPE BRAM_CTRL, MEM_SIZE 65536, MEM_WIDTH 32, READ_LATENCY 1" *)
    output wire        bram_clk,
    (* X_INTERFACE_INFO = "xilinx.com:interface:bram:1.0 BRAM_CHART RST" *)
    output wire        bram_rst,
    (* X_INTERFACE_INFO = "xilinx.com:interface:bram:1.0 BRAM_CHART EN" *)
    output wire        bram_en,
    (* X_INTERFACE_INFO = "xilinx.com:interface:bram:1.0 BRAM_CHART WE" *)
    output wire [3:0]  bram_we,
    (* X_INTERFACE_INFO = "xilinx.com:interface:bram:1.0 BRAM_CHART ADDR" *)
    output wire [31:0] bram_addr,
    (* X_INTERFACE_INFO = "xilinx.com:interface:bram:1.0 BRAM_CHART DIN" *)
    output wire [31:0] bram_din,
    (* X_INTERFACE_INFO = "xilinx.com:interface:bram:1.0 BRAM_CHART DOUT" *)
    input  wire [31:0] bram_dout,

    // 4-lane buttons (BTN0..BTN3) and 4-bit level selection switches (SW0..SW3)
    input  wire [3:0]  button_i,
    input  wire [3:0]  sw_i,

    // 720p video raster input & RBG-packed output for rgb2dvi
    input  wire [11:0] pixel_x_i,
    input  wire [10:0] pixel_y_i,
    input  wire        hsync_i,
    input  wire        vsync_i,
    input  wire        active_video_i,
    output wire [23:0] rgb_o,
    output wire        hsync_o,
    output wire        vsync_o,
    output wire        active_video_o,

    // Status outputs
    output wire [2:0]  game_state_o,
    output wire        chart_ready_o,

    // SSM2603 Audio Codec (I2S + I2C)
    output wire        ac_mclk,
    output wire        ac_bclk,
    output wire        ac_pblrc,
    output wire        ac_pbdat,
    output wire        ac_muten,
    inout  wire        ac_scl,
    inout  wire        ac_sda
);
    wire        sys_rst = ~s_axi_aresetn;
    wire [13:0] word_addr;
    wire [2:0]  judgment_code;
    wire        judgment_valid;
    wire [31:0] audio_fifo_status;
    wire        audio_fifo_wr_en;
    wire [31:0] audio_fifo_wdata;
    wire        audio_fifo_clear;
    wire        is_playing;

    assign bram_clk  = s_axi_aclk;
    assign bram_rst  = sys_rst;
    assign bram_we   = 4'b0000;
    assign bram_din  = 32'h0000_0000;
    assign bram_addr = {16'h0000, word_addr, 2'b00};

    beat_sync_core #(
        .CLK_HZ               (CLK_HZ),
        .SAMPLE_RATE_HZ       (SAMPLE_RATE_HZ),
        .DEBOUNCE_MS          (DEBOUNCE_MS),
        .USE_INTERNAL_TICK    (1),
        .PACK_RBG_FOR_RGB2DVI (1),
        .DUAL_CLOCK_VIDEO     (1)
    ) u_core (
        .clk_i                 (s_axi_aclk),
        .rst_i                 (sys_rst),
        .pixel_clk_i           (pixel_clk_i),
        .pixel_rst_i           (pixel_rst_i),
        .s_axi_awaddr          (s_axi_awaddr),
        .s_axi_awvalid         (s_axi_awvalid),
        .s_axi_awready         (s_axi_awready),
        .s_axi_wdata           (s_axi_wdata),
        .s_axi_wstrb           (s_axi_wstrb),
        .s_axi_wvalid          (s_axi_wvalid),
        .s_axi_wready          (s_axi_wready),
        .s_axi_bresp           (s_axi_bresp),
        .s_axi_bvalid          (s_axi_bvalid),
        .s_axi_bready          (s_axi_bready),
        .s_axi_araddr          (s_axi_araddr),
        .s_axi_arvalid         (s_axi_arvalid),
        .s_axi_arready         (s_axi_arready),
        .s_axi_rdata           (s_axi_rdata),
        .s_axi_rresp           (s_axi_rresp),
        .s_axi_rvalid          (s_axi_rvalid),
        .s_axi_rready          (s_axi_rready),
        .chart_bram_addr_o     (word_addr),
        .chart_bram_en_o       (bram_en),
        .chart_bram_dout_i     (bram_dout),
        .button_i              (button_i),
        .sw_i                  (sw_i),
        .audio_sample_tick_i   (1'b0),
        .audio_level_i         (32'h0000_0000),
        .audio_fifo_status_i   (audio_fifo_status),
        .pixel_x_i             (pixel_x_i),
        .pixel_y_i             (pixel_y_i),
        .hsync_i               (hsync_i),
        .vsync_i               (vsync_i),
        .active_video_i        (active_video_i),
        .rgb_o                 (rgb_o),
        .hsync_o               (hsync_o),
        .vsync_o               (vsync_o),
        .active_video_o        (active_video_o),
        .game_state_o          (game_state_o),
        .chart_ready_o         (chart_ready_o),
        .judgment_code_o       (judgment_code),
        .judgment_valid_o      (judgment_valid),
        .lane_judgment_codes_o (),
        .lane_judgment_valid_o (),
        .score_o               (),
        .combo_o               (),
        .max_combo_o           (),
        .song_time_us_o        (),
        .song_time_ms_o        (),
        .audio_fifo_wr_en_o    (audio_fifo_wr_en),
        .audio_fifo_wdata_o    (audio_fifo_wdata),
        .audio_fifo_clear_o    (audio_fifo_clear),
        .is_playing_o          (is_playing)
    );

    audio_codec_tx #(
        .CLK_HZ          (CLK_HZ),
        .I2C_HZ          (100000),
        .STARTUP_WAIT_MS (2),
        .VMID_WAIT_MS    (40)
    ) u_audio_tx (
        .clk_i             (s_axi_aclk),
        .rst_i             (sys_rst),
        .play_enable_i     (is_playing),
        .judgment_valid_i  (judgment_valid),
        .judgment_code_i   (judgment_code),
        .pcm_fifo_wr_en_i  (audio_fifo_wr_en),
        .pcm_fifo_wdata_i  (audio_fifo_wdata),
        .pcm_fifo_clear_i  (audio_fifo_clear),
        .pcm_fifo_status_o (audio_fifo_status),
        .pcm_ext_valid_i   (1'b0),
        .pcm_ext_left_i    (16'sd0),
        .pcm_ext_right_i   (16'sd0),
        .sample_tick_o     (),
        .init_done_o       (),
        .init_err_o        (),
        .ac_mclk_o         (ac_mclk),
        .ac_bclk_o         (ac_bclk),
        .ac_pblrc_o        (ac_pblrc),
        .ac_pbdat_o        (ac_pbdat),
        .ac_muten_o        (ac_muten),
        .ac_scl_io         (ac_scl),
        .ac_sda_io         (ac_sda)
    );
endmodule
