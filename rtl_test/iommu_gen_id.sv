/***************************************************************************************
* Copyright (c) 2024 Beijing Institute of Open Source Chip (BOSC)
*
* OpenIOMMU is licensed under Mulan PSL v2.
* You can use this software according to the terms and conditions of the Mulan PSL v2.
* You may obtain a copy of Mulan PSL v2 at:
*          http://license.coscl.org.cn/MulanPSL2
*
* THIS SOFTWARE IS PROVIDED ON AN "AS IS" BASIS, WITHOUT WARRANTIES OF ANY KIND,
* EITHER EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO NON-INFRINGEMENT,
* MERCHANTABILITY OR FIT FOR A PARTICULAR PURPOSE.
*
* See the Mulan PSL v2 for more details.
***************************************************************************************/

module iommu_gen_id(
    input                   clk,
    input                   rstn,

    input                   gen_psel_i,
    input                   gen_penable_i,
    input                   gen_pwrite_i,
    input   [31:0]          gen_paddr_i,
    input   [31:0]          gen_pwdata_i,
    output logic [31:0]     gen_prdata_o,
    output                  gen_pready_o,
    output                  gen_pslverr_o,

    output logic            hw_bypass_en_o,
    output logic            mmio_did_pid_en_o,
    output logic            device_dma_or_trafficgen_o,
    output logic            monitor_src_sel_o,
    output logic            iommu_sf_rstn_o,

    input   [39:0]          gen_araddr_i,
    input   [53:0]          gen_aruser_i,
    output                  gen_ar_transed_o,
    output                  gen_ar_pv_o,
    output  [19:0]          gen_ar_pid_o,
    output  [23:0]          gen_ar_did_o,

    input   [39:0]          gen_awaddr_i,
    input   [53:0]          gen_awuser_i,
    output                  gen_aw_transed_o,
    output                  gen_aw_pv_o,
    output  [19:0]          gen_aw_pid_o,
    output  [23:0]          gen_aw_did_o
);

    logic                           monitor_capture_event_0;
    logic                           monitor_reset_event_0;
    logic                           traffic_start_0;
    logic                           traffic_stop_0;
    wire                            monitor_interrupt_0;

    assign monitor_interrupt_0 = 1'b0;
    assign gen_pready_o        = 1'b1;
    assign gen_pslverr_o       = 1'b0;

    // addr:'d0
    // [0]: hw_bypass_en. 1:enable, 0:disable; default:1
    // [1]: mmio_did_pid_en. 1:enable, 0:disable; default:0
    // [2]: device_dma_or_trafficgen. 1: axi-traffic-gen 0: dma
    // [3]: monitor_src_sel 1:out MST port 0:muxed in SLV port
    // [30:4]: reserved
    always@(posedge clk or negedge rstn) begin
        if(~rstn) begin
            hw_bypass_en_o              <= 1'b1;
            mmio_did_pid_en_o           <= 1'b0;
            device_dma_or_trafficgen_o  <= 'd0;
            monitor_src_sel_o           <= 'd0;
            iommu_sf_rstn_o             <= 1'b1;
        end
        else begin
            iommu_sf_rstn_o             <= 1'b1;
            if(gen_penable_i & gen_pwrite_i & gen_psel_i & gen_paddr_i[11:0]=='d0) begin
                hw_bypass_en_o              <= gen_pwdata_i[0];
                mmio_did_pid_en_o           <= gen_pwdata_i[1];
                device_dma_or_trafficgen_o  <= gen_pwdata_i[2];
                monitor_src_sel_o           <= gen_pwdata_i[3];
                iommu_sf_rstn_o             <= gen_pwdata_i[31];
            end
        end
    end

    // addr: 'd16
    // [0] : monitor_capture_event_0    ,
    // [1] : monitor_reset_event_0      ,
    // [2] : traffic_start_0            ,
    // [3] : traffic_stop_0             ,
    // [4] : monitor_interrupt_0, RO
    // [31:5]: reserved

    always@(posedge clk or negedge rstn) begin
        if(~rstn) begin
            monitor_capture_event_0         <= 1'b0;
            monitor_reset_event_0           <= 1'b0;
            traffic_start_0                 <= 'd0;
            traffic_stop_0                  <= 'd0;
        end
        else begin
            if(gen_penable_i & gen_pwrite_i & gen_psel_i & gen_paddr_i[11:0]=='d16) begin
                monitor_capture_event_0     <= gen_pwdata_i[0];
                monitor_reset_event_0       <= gen_pwdata_i[1];
                traffic_start_0             <= gen_pwdata_i[2];
                traffic_stop_0              <= gen_pwdata_i[3];
            end
            else begin
                monitor_capture_event_0     <= 1'b0;
                monitor_reset_event_0       <= 1'b0;
                traffic_start_0             <= 1'b0;
                traffic_stop_0              <= 1'b0;
            end
        end
    end

    logic [7:0] [23:0]              did;
    logic [7:0] [19:0]              pid;
    logic [7:0] [0:0]               pid_v;
    logic [7:0] [0:0]               transed;
    logic [7:0] [31:0]              addr_31_0_start;
    logic [7:0] [31:0]              addr_63_32_start;
    logic [7:0] [31:0]              addr_31_0_end;
    logic [7:0] [31:0]              addr_63_32_end;
    // addr:'d128 + 0  + 4 * i -> did[i]
    //      'd128 + 32 + 4 * i -> pid[i]
    //      'd128 + 64 + 8 * i -> {addr_63_32_start[i], addr_31_0_start[i]}
    //      'd128 + 128+ 8 * i -> {addr_63_32_end[i],   addr_31_0_end[i]}
genvar i;
generate
    for(i=0; i<8; i++) begin
        always@(posedge clk or negedge rstn) begin
            if(~rstn) begin
                did[i]  <= 'd0;
            end
            else begin
                if(gen_penable_i & gen_pwrite_i & gen_psel_i & gen_paddr_i[11:0]==('d128+'d0+'d4*i)) begin
                    did[i]  <= gen_pwdata_i[23:0];
                end
            end
        end

        always@(posedge clk or negedge rstn) begin
            if(~rstn) begin
                pid[i]  <= 'd0;
                pid_v[i]<= 'b0;
                transed[i]<= 1'b0;
            end
            else begin
                if(gen_penable_i & gen_pwrite_i & gen_psel_i & gen_paddr_i[11:0]==('d128+'d32+'d4*i)) begin
                    pid[i]  <= gen_pwdata_i[19:0];
                    pid_v[i]<= gen_pwdata_i[20];
                    transed[i]<= gen_pwdata_i[21];
                end
            end
        end

        always@(posedge clk or negedge rstn) begin
            if(~rstn) begin
                addr_31_0_start[i]  <= 32'hffff_ffff;
            end
            else begin
                if(gen_penable_i & gen_pwrite_i & gen_psel_i & gen_paddr_i[11:0]==('d128+'d64+'d8*i)) begin
                    addr_31_0_start[i]  <= gen_pwdata_i[31:0];
                end
            end
        end

        always@(posedge clk or negedge rstn) begin
            if(~rstn) begin
                addr_63_32_start[i] <= 32'hffff_ffff;
            end
            else begin
                if(gen_penable_i & gen_pwrite_i & gen_psel_i & gen_paddr_i[11:0]==('d128+'d64+'d8*i+'d4)) begin
                    addr_63_32_start[i]  <= gen_pwdata_i[31:0];
                end
            end
        end

        always@(posedge clk or negedge rstn) begin
            if(~rstn) begin
                addr_31_0_end[i]    <= 32'hffff_ffff;
            end
            else begin
                if(gen_penable_i & gen_pwrite_i & gen_psel_i & gen_paddr_i[11:0]==('d128+'d128+'d8*i)) begin
                    addr_31_0_end[i]  <= gen_pwdata_i[31:0];
                end
            end
        end

        always@(posedge clk or negedge rstn) begin
            if(~rstn) begin
                addr_63_32_end[i]   <= 32'hffff_ffff;
            end
            else begin
                if(gen_penable_i & gen_pwrite_i & gen_psel_i & gen_paddr_i[11:0]==('d128+'d128+'d8*i+'d4)) begin
                    addr_63_32_end[i]  <= gen_pwdata_i[31:0];
                end
            end
        end


    end
endgenerate


    always@(posedge clk or negedge rstn) begin
        if(~rstn)
            gen_prdata_o <= 'd0;
        else begin
            if(~gen_pwrite_i & gen_psel_i) begin
                case(gen_paddr_i[11:0])
                'd0:    gen_prdata_o <= {
                                                iommu_sf_rstn_o,
                                                27'd0,
                                                monitor_src_sel_o,
                                                device_dma_or_trafficgen_o,
                                                mmio_did_pid_en_o,
                                                hw_bypass_en_o
                                                };
                'd16:   gen_prdata_o <= {
                                                27'd0,
                                                monitor_interrupt_0,
                                                traffic_stop_0,
                                                traffic_start_0,
                                                monitor_reset_event_0,
                                                monitor_capture_event_0
                                                };
                'd128:  gen_prdata_o <= {8'd0, did[0]};
                'd132:  gen_prdata_o <= {8'd0, did[1]};
                'd136:  gen_prdata_o <= {8'd0, did[2]};
                'd140:  gen_prdata_o <= {8'd0, did[3]};
                'd144:  gen_prdata_o <= {8'd0, did[4]};
                'd148:  gen_prdata_o <= {8'd0, did[5]};
                'd152:  gen_prdata_o <= {8'd0, did[6]};
                'd156:  gen_prdata_o <= {8'd0, did[7]};

                'd160:  gen_prdata_o <= {10'd0, transed[0], pid_v[0], pid[0]};
                'd164:  gen_prdata_o <= {10'd0, transed[1], pid_v[1], pid[1]};
                'd168:  gen_prdata_o <= {10'd0, transed[2], pid_v[2], pid[2]};
                'd172:  gen_prdata_o <= {10'd0, transed[3], pid_v[3], pid[3]};
                'd176:  gen_prdata_o <= {10'd0, transed[4], pid_v[4], pid[4]};
                'd180:  gen_prdata_o <= {10'd0, transed[5], pid_v[5], pid[5]};
                'd184:  gen_prdata_o <= {10'd0, transed[6], pid_v[6], pid[6]};
                'd188:  gen_prdata_o <= {10'd0, transed[7], pid_v[7], pid[7]};

                'd192:  gen_prdata_o <= addr_31_0_start[0];
                'd200:  gen_prdata_o <= addr_31_0_start[1];
                'd208:  gen_prdata_o <= addr_31_0_start[2];
                'd216:  gen_prdata_o <= addr_31_0_start[3];
                'd224:  gen_prdata_o <= addr_31_0_start[4];
                'd232:  gen_prdata_o <= addr_31_0_start[5];
                'd240:  gen_prdata_o <= addr_31_0_start[6];
                'd248:  gen_prdata_o <= addr_31_0_start[7];

                'd196:  gen_prdata_o <= addr_63_32_start[0];
                'd204:  gen_prdata_o <= addr_63_32_start[1];
                'd212:  gen_prdata_o <= addr_63_32_start[2];
                'd220:  gen_prdata_o <= addr_63_32_start[3];
                'd228:  gen_prdata_o <= addr_63_32_start[4];
                'd236:  gen_prdata_o <= addr_63_32_start[5];
                'd244:  gen_prdata_o <= addr_63_32_start[6];
                'd252:  gen_prdata_o <= addr_63_32_start[7];

                'd256:  gen_prdata_o <= addr_31_0_end[0];
                'd264:  gen_prdata_o <= addr_31_0_end[1];
                'd272:  gen_prdata_o <= addr_31_0_end[2];
                'd280:  gen_prdata_o <= addr_31_0_end[3];
                'd288:  gen_prdata_o <= addr_31_0_end[4];
                'd296:  gen_prdata_o <= addr_31_0_end[5];
                'd304:  gen_prdata_o <= addr_31_0_end[6];
                'd312:  gen_prdata_o <= addr_31_0_end[7];

                'd260:  gen_prdata_o <= addr_63_32_end[0];
                'd268:  gen_prdata_o <= addr_63_32_end[1];
                'd276:  gen_prdata_o <= addr_63_32_end[2];
                'd284:  gen_prdata_o <= addr_63_32_end[3];
                'd292:  gen_prdata_o <= addr_63_32_end[4];
                'd300:  gen_prdata_o <= addr_63_32_end[5];
                'd308:  gen_prdata_o <= addr_63_32_end[6];
                'd316:  gen_prdata_o <= addr_63_32_end[7];

                default:gen_prdata_o <= 'd0;
                endcase
            end
        end
    end


    logic [63:0]                    gen_awaddr_ext;
    logic [63:0]                    gen_araddr_ext;
    assign gen_awaddr_ext = {24'd0, gen_awaddr_i};
    assign gen_araddr_ext = {24'd0, gen_araddr_i};

    assign gen_aw_did_o        = (gen_awaddr_ext>={addr_63_32_start[0], addr_31_0_start[0]} & gen_awaddr_ext<{addr_63_32_end[0], addr_31_0_end[0]}) ? did[0] :
                                (gen_awaddr_ext>={addr_63_32_start[1], addr_31_0_start[1]} & gen_awaddr_ext<{addr_63_32_end[1], addr_31_0_end[1]}) ? did[1] :
                                (gen_awaddr_ext>={addr_63_32_start[2], addr_31_0_start[2]} & gen_awaddr_ext<{addr_63_32_end[2], addr_31_0_end[2]}) ? did[2] :
                                (gen_awaddr_ext>={addr_63_32_start[3], addr_31_0_start[3]} & gen_awaddr_ext<{addr_63_32_end[3], addr_31_0_end[3]}) ? did[3] :
                                (gen_awaddr_ext>={addr_63_32_start[4], addr_31_0_start[4]} & gen_awaddr_ext<{addr_63_32_end[4], addr_31_0_end[4]}) ? did[4] :
                                (gen_awaddr_ext>={addr_63_32_start[5], addr_31_0_start[5]} & gen_awaddr_ext<{addr_63_32_end[5], addr_31_0_end[5]}) ? did[5] :
                                (gen_awaddr_ext>={addr_63_32_start[6], addr_31_0_start[6]} & gen_awaddr_ext<{addr_63_32_end[6], addr_31_0_end[6]}) ? did[6] :
                                (gen_awaddr_ext>={addr_63_32_start[7], addr_31_0_start[7]} & gen_awaddr_ext<{addr_63_32_end[7], addr_31_0_end[7]}) ? did[7] : gen_awuser_i[31:8];

    assign gen_aw_pid_o        = (gen_awaddr_ext>={addr_63_32_start[0], addr_31_0_start[0]} & gen_awaddr_ext<{addr_63_32_end[0], addr_31_0_end[0]}) ? pid[0] :
                                (gen_awaddr_ext>={addr_63_32_start[1], addr_31_0_start[1]} & gen_awaddr_ext<{addr_63_32_end[1], addr_31_0_end[1]}) ? pid[1] :
                                (gen_awaddr_ext>={addr_63_32_start[2], addr_31_0_start[2]} & gen_awaddr_ext<{addr_63_32_end[2], addr_31_0_end[2]}) ? pid[2] :
                                (gen_awaddr_ext>={addr_63_32_start[3], addr_31_0_start[3]} & gen_awaddr_ext<{addr_63_32_end[3], addr_31_0_end[3]}) ? pid[3] :
                                (gen_awaddr_ext>={addr_63_32_start[4], addr_31_0_start[4]} & gen_awaddr_ext<{addr_63_32_end[4], addr_31_0_end[4]}) ? pid[4] :
                                (gen_awaddr_ext>={addr_63_32_start[5], addr_31_0_start[5]} & gen_awaddr_ext<{addr_63_32_end[5], addr_31_0_end[5]}) ? pid[5] :
                                (gen_awaddr_ext>={addr_63_32_start[6], addr_31_0_start[6]} & gen_awaddr_ext<{addr_63_32_end[6], addr_31_0_end[6]}) ? pid[6] :
                                (gen_awaddr_ext>={addr_63_32_start[7], addr_31_0_start[7]} & gen_awaddr_ext<{addr_63_32_end[7], addr_31_0_end[7]}) ? pid[7] : gen_awuser_i[51:32];

    assign gen_aw_pv_o         = (gen_awaddr_ext>={addr_63_32_start[0], addr_31_0_start[0]} & gen_awaddr_ext<{addr_63_32_end[0], addr_31_0_end[0]}) ? pid_v[0] :
                                (gen_awaddr_ext>={addr_63_32_start[1], addr_31_0_start[1]} & gen_awaddr_ext<{addr_63_32_end[1], addr_31_0_end[1]}) ? pid_v[1] :
                                (gen_awaddr_ext>={addr_63_32_start[2], addr_31_0_start[2]} & gen_awaddr_ext<{addr_63_32_end[2], addr_31_0_end[2]}) ? pid_v[2] :
                                (gen_awaddr_ext>={addr_63_32_start[3], addr_31_0_start[3]} & gen_awaddr_ext<{addr_63_32_end[3], addr_31_0_end[3]}) ? pid_v[3] :
                                (gen_awaddr_ext>={addr_63_32_start[4], addr_31_0_start[4]} & gen_awaddr_ext<{addr_63_32_end[4], addr_31_0_end[4]}) ? pid_v[4] :
                                (gen_awaddr_ext>={addr_63_32_start[5], addr_31_0_start[5]} & gen_awaddr_ext<{addr_63_32_end[5], addr_31_0_end[5]}) ? pid_v[5] :
                                (gen_awaddr_ext>={addr_63_32_start[6], addr_31_0_start[6]} & gen_awaddr_ext<{addr_63_32_end[6], addr_31_0_end[6]}) ? pid_v[6] :
                                (gen_awaddr_ext>={addr_63_32_start[7], addr_31_0_start[7]} & gen_awaddr_ext<{addr_63_32_end[7], addr_31_0_end[7]}) ? pid_v[7] : gen_awuser_i[52];

    assign gen_aw_transed_o    = (gen_awaddr_ext>={addr_63_32_start[0], addr_31_0_start[0]} & gen_awaddr_ext<{addr_63_32_end[0], addr_31_0_end[0]}) ? transed[0] :
                                (gen_awaddr_ext>={addr_63_32_start[1], addr_31_0_start[1]} & gen_awaddr_ext<{addr_63_32_end[1], addr_31_0_end[1]}) ? transed[1] :
                                (gen_awaddr_ext>={addr_63_32_start[2], addr_31_0_start[2]} & gen_awaddr_ext<{addr_63_32_end[2], addr_31_0_end[2]}) ? transed[2] :
                                (gen_awaddr_ext>={addr_63_32_start[3], addr_31_0_start[3]} & gen_awaddr_ext<{addr_63_32_end[3], addr_31_0_end[3]}) ? transed[3] :
                                (gen_awaddr_ext>={addr_63_32_start[4], addr_31_0_start[4]} & gen_awaddr_ext<{addr_63_32_end[4], addr_31_0_end[4]}) ? transed[4] :
                                (gen_awaddr_ext>={addr_63_32_start[5], addr_31_0_start[5]} & gen_awaddr_ext<{addr_63_32_end[5], addr_31_0_end[5]}) ? transed[5] :
                                (gen_awaddr_ext>={addr_63_32_start[6], addr_31_0_start[6]} & gen_awaddr_ext<{addr_63_32_end[6], addr_31_0_end[6]}) ? transed[6] :
                                (gen_awaddr_ext>={addr_63_32_start[7], addr_31_0_start[7]} & gen_awaddr_ext<{addr_63_32_end[7], addr_31_0_end[7]}) ? transed[7] : gen_awuser_i[53];


    assign gen_ar_did_o        = (gen_araddr_ext>={addr_63_32_start[0], addr_31_0_start[0]} & gen_araddr_ext<{addr_63_32_end[0], addr_31_0_end[0]}) ? did[0] :
                                (gen_araddr_ext>={addr_63_32_start[1], addr_31_0_start[1]} & gen_araddr_ext<{addr_63_32_end[1], addr_31_0_end[1]}) ? did[1] :
                                (gen_araddr_ext>={addr_63_32_start[2], addr_31_0_start[2]} & gen_araddr_ext<{addr_63_32_end[2], addr_31_0_end[2]}) ? did[2] :
                                (gen_araddr_ext>={addr_63_32_start[3], addr_31_0_start[3]} & gen_araddr_ext<{addr_63_32_end[3], addr_31_0_end[3]}) ? did[3] :
                                (gen_araddr_ext>={addr_63_32_start[4], addr_31_0_start[4]} & gen_araddr_ext<{addr_63_32_end[4], addr_31_0_end[4]}) ? did[4] :
                                (gen_araddr_ext>={addr_63_32_start[5], addr_31_0_start[5]} & gen_araddr_ext<{addr_63_32_end[5], addr_31_0_end[5]}) ? did[5] :
                                (gen_araddr_ext>={addr_63_32_start[6], addr_31_0_start[6]} & gen_araddr_ext<{addr_63_32_end[6], addr_31_0_end[6]}) ? did[6] :
                                (gen_araddr_ext>={addr_63_32_start[7], addr_31_0_start[7]} & gen_araddr_ext<{addr_63_32_end[7], addr_31_0_end[7]}) ? did[7] : gen_aruser_i[31:8];

    assign gen_ar_pid_o        = (gen_araddr_ext>={addr_63_32_start[0], addr_31_0_start[0]} & gen_araddr_ext<{addr_63_32_end[0], addr_31_0_end[0]}) ? pid[0] :
                                (gen_araddr_ext>={addr_63_32_start[1], addr_31_0_start[1]} & gen_araddr_ext<{addr_63_32_end[1], addr_31_0_end[1]}) ? pid[1] :
                                (gen_araddr_ext>={addr_63_32_start[2], addr_31_0_start[2]} & gen_araddr_ext<{addr_63_32_end[2], addr_31_0_end[2]}) ? pid[2] :
                                (gen_araddr_ext>={addr_63_32_start[3], addr_31_0_start[3]} & gen_araddr_ext<{addr_63_32_end[3], addr_31_0_end[3]}) ? pid[3] :
                                (gen_araddr_ext>={addr_63_32_start[4], addr_31_0_start[4]} & gen_araddr_ext<{addr_63_32_end[4], addr_31_0_end[4]}) ? pid[4] :
                                (gen_araddr_ext>={addr_63_32_start[5], addr_31_0_start[5]} & gen_araddr_ext<{addr_63_32_end[5], addr_31_0_end[5]}) ? pid[5] :
                                (gen_araddr_ext>={addr_63_32_start[6], addr_31_0_start[6]} & gen_araddr_ext<{addr_63_32_end[6], addr_31_0_end[6]}) ? pid[6] :
                                (gen_araddr_ext>={addr_63_32_start[7], addr_31_0_start[7]} & gen_araddr_ext<{addr_63_32_end[7], addr_31_0_end[7]}) ? pid[7] : gen_aruser_i[51:32];

    assign gen_ar_pv_o         = (gen_araddr_ext>={addr_63_32_start[0], addr_31_0_start[0]} & gen_araddr_ext<{addr_63_32_end[0], addr_31_0_end[0]}) ? pid_v[0] :
                                (gen_araddr_ext>={addr_63_32_start[1], addr_31_0_start[1]} & gen_araddr_ext<{addr_63_32_end[1], addr_31_0_end[1]}) ? pid_v[1] :
                                (gen_araddr_ext>={addr_63_32_start[2], addr_31_0_start[2]} & gen_araddr_ext<{addr_63_32_end[2], addr_31_0_end[2]}) ? pid_v[2] :
                                (gen_araddr_ext>={addr_63_32_start[3], addr_31_0_start[3]} & gen_araddr_ext<{addr_63_32_end[3], addr_31_0_end[3]}) ? pid_v[3] :
                                (gen_araddr_ext>={addr_63_32_start[4], addr_31_0_start[4]} & gen_araddr_ext<{addr_63_32_end[4], addr_31_0_end[4]}) ? pid_v[4] :
                                (gen_araddr_ext>={addr_63_32_start[5], addr_31_0_start[5]} & gen_araddr_ext<{addr_63_32_end[5], addr_31_0_end[5]}) ? pid_v[5] :
                                (gen_araddr_ext>={addr_63_32_start[6], addr_31_0_start[6]} & gen_araddr_ext<{addr_63_32_end[6], addr_31_0_end[6]}) ? pid_v[6] :
                                (gen_araddr_ext>={addr_63_32_start[7], addr_31_0_start[7]} & gen_araddr_ext<{addr_63_32_end[7], addr_31_0_end[7]}) ? pid_v[7] : gen_aruser_i[52];

    assign gen_ar_transed_o    = (gen_araddr_ext>={addr_63_32_start[0], addr_31_0_start[0]} & gen_araddr_ext<{addr_63_32_end[0], addr_31_0_end[0]}) ? transed[0] :
                                (gen_araddr_ext>={addr_63_32_start[1], addr_31_0_start[1]} & gen_araddr_ext<{addr_63_32_end[1], addr_31_0_end[1]}) ? transed[1] :
                                (gen_araddr_ext>={addr_63_32_start[2], addr_31_0_start[2]} & gen_araddr_ext<{addr_63_32_end[2], addr_31_0_end[2]}) ? transed[2] :
                                (gen_araddr_ext>={addr_63_32_start[3], addr_31_0_start[3]} & gen_araddr_ext<{addr_63_32_end[3], addr_31_0_end[3]}) ? transed[3] :
                                (gen_araddr_ext>={addr_63_32_start[4], addr_31_0_start[4]} & gen_araddr_ext<{addr_63_32_end[4], addr_31_0_end[4]}) ? transed[4] :
                                (gen_araddr_ext>={addr_63_32_start[5], addr_31_0_start[5]} & gen_araddr_ext<{addr_63_32_end[5], addr_31_0_end[5]}) ? transed[5] :
                                (gen_araddr_ext>={addr_63_32_start[6], addr_31_0_start[6]} & gen_araddr_ext<{addr_63_32_end[6], addr_31_0_end[6]}) ? transed[6] :
                                (gen_araddr_ext>={addr_63_32_start[7], addr_31_0_start[7]} & gen_araddr_ext<{addr_63_32_end[7], addr_31_0_end[7]}) ? transed[7] : gen_aruser_i[53];

endmodule
