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

module iommu_atd_t2r
    (
    input                           iommu_clk,
    input                           iommu_rstn,

    //DTI_ATS_CONDIS_REQ
    input                           atd_t2r_connecting_i,
    output                          atd_t2r_link_up_o,
    input   [7:0]                   atd_t2r_tok_trans_req_i,
    input   [4:0]                   atd_t2r_tok_inv_gnt_i,

    //DTI_ATS_TRANS_RESP
    //ats_ptw_result:ptw -> pcie-rc
    input                           ats_resp_wen_i,
    input   [113:0]                 ats_resp_wdata_i,
    output                          ats_resp_full_o,

    //DTI_ATS_TRANS_FAULT
    input                           ats_fault_wen_i,
    input   [15:0]                  ats_fault_wdata_i,
    output                          ats_fault_full_o,

    //DTI_ATS_INV_REQ
    //flush/invalidation: cq -> pcie-rc -> atc
    input                           ats_inv_wen_i,
    input   [127:0]                 ats_inv_wdata_i,
    output                          ats_inv_full_o,

    //DTI_ATS_INV_ACK
    //pulse signal,calc timeout
    input                           ats_inv_ack_i,

    //DTI_ATS_SYNC_REQ//from cq
    input                           ats_sync_req_i,
    //pulse signal,calc timeout//from r2t
    input                           ats_sync_ack_i,
    output                          ats_sync_done_o,

    //DTI_ATS_PAGE_RESP
    //ats_pri_fault_result:cdw -> pcie-rc
    input                           pri_resp_wen_i,
    input   [79:0]                  pri_resp_wdata_i,
    output                          pri_resp_full_o,

    //DTI_ATS_PAGE_ACK//pulse
    //DTI_ATS_PAGE_RESPACK//pulse
    input                           ats_page_ack_i,
    input                           ats_page_respack_i,

    //output to pcie-rc
    output                          atd_t2r_tvalid_o,
    input                           atd_t2r_tready_i,
    output   [63:0]                 atd_t2r_tdata_o,
    output   [7:0]                  atd_t2r_tstrb_o,
    output   [7:0]                  atd_t2r_tkeep_o,
    output                          atd_t2r_tlast_o,
    output   [3:0]                  atd_t2r_tid_o
);

    localparam  logic   [3:0]   DTI_ATSv1   = 4'b0000;
    localparam  logic   [3:0]   DTI_ATSv2   = 4'b0001;
    localparam  logic   [3:0]   DTI_ATSv3   = 4'b0010;
    localparam  logic   [3:0]   DTI_ATSv1_OAS   = 4'b0010;//1TB

    localparam  logic   [3:0]   CONDIS_ACK  = 4'b0000;
    localparam  logic   [3:0]   TRANS_FAULT = 4'b0001;
    localparam  logic   [3:0]   TRANS_RESP  = 4'b0010;
    localparam  logic   [3:0]   INV_REQ     = 4'b1100;
    localparam  logic   [3:0]   SYNC_REQ    = 4'b1101;
    localparam  logic   [3:0]   PAGE_ACK    = 4'b1000;
    localparam  logic   [3:0]   PAGE_RESP   = 4'b1001;

    localparam  logic   [7:0]   MAX_TRANS_TOK_ENC = 8'd15;

   // FSM states
    enum logic [3:0] {
    IDLE,
    T2R_CONDIS_ACK,
    T2R_CONNECTED,
    T2R_INV_RD,
    T2R_FAULT_RD,
    T2R_ATS_RD,
    T2R_PRI_PRGR_RD,
    T2R_PRI_RD,
    T2R_INV_LAST,
    T2R_ATS_LAST,
    T2R_PRI_PRGR_LAST,
    T2R_PRI_LAST,
    T2R_SYNC_LAST,
    T2R_PG_ACK_LAST,
    T2R_DISCON_ACK
    } t2r_cs,t2r_ns;


    logic                       ats_fault_empty;
    logic                       ats_fault_ren;
    logic   [15:0]              ats_fault_dout;
    //input from cq and then to acd
    logic                       ats_inv_full;
    logic                       ats_inv_empty;
    logic                       ats_inv_ren;
    logic   [127:0]             ats_inv_dout;

    logic                       pri_prgr_pv;
    logic   [19:0]              pri_prgr_pid;
    logic   [23:0]              pri_prgr_did;
    logic   [8:0]               pri_prgr_prg_index;
    logic   [1:0]               pri_prgr_resp;

    logic                       pri_prgr_full;
    logic                       pri_prgr_empty;
    logic                       pri_prgr_wen;
    logic   [79:0]              pri_prgr_wdata;
    logic                       pri_prgr_ren;
    logic   [79:0]              pri_prgr_dout;
    logic   [15:0]              pri_prgr_rdata;

    logic                       pri_resp_full;
    logic                       pri_resp_empty;
    logic                       pri_resp_ren;
    logic   [79:0]              pri_resp_dout;
    logic   [15:0]              pri_resp_rdata;

    logic                       ats_resp_empty;
    logic                       ats_resp_ren;
    logic   [113:0]             ats_resp_dout;
    logic   [95:0]              ats_resp_rdata;

    logic                       ats_inv_pv;
    logic                       ats_inv_dsv;
    logic                       ats_inv_g;
    logic   [19:0]              ats_inv_pid;
    logic   [15:0]              ats_inv_rid;
    logic   [7:0]               ats_inv_dseg;
    logic   [51:0]              ats_inv_addr;
    logic   [5:0]               ats_inv_range;
    logic   [7:0]               ats_inv_operation;
    logic   [19:0]              ats_inv_ssid;
    logic   [23:0]              ats_inv_sid;
//    logic   [127:0]             ats_inv_data;

    logic                       ats_inv_wen;
    logic   [127:0]             ats_inv_wdata;
    logic   [63:0]              ats_inv_rdata;

    logic                       atd_t2r_link_up;
    logic                       t2r_ats_end;
    logic   [7:0]               atd_t2r_tkeep;
    logic                       atd_t2r_tvalid;
    logic                       atd_t2r_tlast;
    logic   [63:0]              atd_t2r_tdata;
    logic   [7:0]               tok_trans_gnt;
    logic                       inv_req_en;
    logic                       inv_ack_en;
    logic   [4:0]               inv_outstanding_cnt;
    logic                       inv_token_available;
    logic                       ats_sync_done;
    logic                       ats_sync_req_valid;
    logic                       ats_sync_pending;
    logic                       ats_page_ack_valid;

////////************************************************************************///////
//cq invalid signals to acd
////////************************************************************************///////
atd_sync_fifo
    #(
    .FIFO_WID       (114),
    .FIFO_DEPTH_WID (4),
    .FIFO_DEPTH     (16),
    .REG_OUT        (0)
    )
u0_t2r_ats_resp_wfifo(
    .clk                (iommu_clk),
    .rstn               (iommu_rstn),
    .wen                (ats_resp_wen_i),
    .ren                (ats_resp_ren),
    .din                (ats_resp_wdata_i),
    .dout               (ats_resp_dout),
    .full               (ats_resp_full_o),
    .empty              (ats_resp_empty)
   );

atd_sync_fifo
    #(
    .FIFO_WID       (16),
    .FIFO_DEPTH_WID (4),
    .FIFO_DEPTH     (16),
    .REG_OUT        (0)
    )
u1_t2r_ats_fault_wfifo(
    .clk                (iommu_clk),
    .rstn               (iommu_rstn),
    .wen                (ats_fault_wen_i),
    .ren                (ats_fault_ren),
    .din                (ats_fault_wdata_i),
    .dout               (ats_fault_dout),
    .full               (ats_fault_full_o),
    .empty              (ats_fault_empty)
   );

////////************************************************************************///////
//ats invalid signals to acd
////////************************************************************************///////
assign ats_inv_wen = ats_inv_wen_i && (ats_inv_wdata_i[9:7] == 3'd0) && (ats_inv_wdata_i[6:0] == 7'd4);

assign ats_inv_pv = ats_inv_wdata_i[32];
assign ats_inv_dsv = ats_inv_wdata_i[33];
assign ats_inv_g = ats_inv_wdata_i[64];
assign ats_inv_pid = ats_inv_wdata_i[31:12];
assign ats_inv_rid  = ats_inv_wdata_i[55:40];
assign ats_inv_dseg = ats_inv_wdata_i[63:56];
assign ats_inv_addr = ats_inv_wdata_i[127:76];
// PCIe S=1: number of trailing one bits in VA[63:12] plus one.
// Low VA bits covered by RANGE are ignored by DTI. Saturate at all addresses.
always@(*) begin
    if (!iommu_rstn)
        ats_inv_range = 6'd0;
    else if (!ats_inv_wdata_i[75])
        ats_inv_range = 6'd0;
    else begin
        ats_inv_range = 6'd52;
        for (int i = 50; i >= 0; i--)
            if (!ats_inv_addr[i])
                ats_inv_range = 6'(i + 1);
    end
end

assign ats_inv_operation = !ats_inv_pv ? 8'h31 : ats_inv_g  ? 8'h33 : 8'h39;
assign ats_inv_ssid = (ats_inv_pv && !ats_inv_g) ? ats_inv_pid : 20'd0;
assign ats_inv_sid = {ats_inv_dsv ? ats_inv_dseg : 8'd0, ats_inv_rid};
assign ats_inv_wdata = {ats_inv_addr[51:0],6'd0,ats_inv_range[5:0],8'd0,ats_inv_sid,ats_inv_ssid[19:0],ats_inv_operation[7:0],INV_REQ};

atd_sync_fifo
    #(
    .FIFO_WID       (128),
    .FIFO_DEPTH_WID (3),
    .FIFO_DEPTH     (8),
    .REG_OUT        (0)
    )
u1_t2r_ats_inv_wfifo(
    .clk                (iommu_clk),
    .rstn               (iommu_rstn),
    .wen                (ats_inv_wen),
    .ren                (ats_inv_ren),
    .din                (ats_inv_wdata),
    .dout               (ats_inv_dout),
    .full               (ats_inv_full),
    .empty              (ats_inv_empty)
   );


assign ats_inv_full_o = (atd_t2r_link_up && !atd_t2r_connecting_i) ||
                        ((ats_inv_wdata_i[9:7] == 3'd1) && pri_prgr_full) ||
                        ((ats_inv_wdata_i[9:7] != 3'd1) && ats_inv_full);
////////***********************************************************************///////
//pri_resp signals to acd
////////***********************************************************************///////
assign pri_prgr_wen = ats_inv_wen_i && (ats_inv_wdata_i[9:7] == 3'd1) && (ats_inv_wdata_i[6:0] == 7'd4);
assign pri_prgr_pv = ats_inv_wdata_i[32];
assign pri_prgr_pid = pri_prgr_pv ? ats_inv_wdata_i[31:12] : 20'd0;
assign pri_prgr_did = {ats_inv_wdata_i[33] ? ats_inv_wdata_i[63:56] : 8'd0,ats_inv_wdata_i[55:40]};
assign pri_prgr_prg_index = ats_inv_wdata_i[104:96];

always@(*) begin
    if (!iommu_rstn)
        pri_prgr_resp = 2'b00;
    else case (ats_inv_wdata_i[111:108])
        4'h0:    pri_prgr_resp = 2'b10;
        4'h1:    pri_prgr_resp = 2'b01;
        4'hf:    pri_prgr_resp = 2'b00;
        default: pri_prgr_resp = 2'b00;
    endcase
end

assign pri_prgr_wdata = {2'd0,pri_prgr_resp,3'd0,pri_prgr_prg_index,8'd0,pri_prgr_did,pri_prgr_pid,pri_prgr_pv,7'd0,PAGE_RESP};

//pri resp from cq ats invalid prgr_resp
atd_sync_fifo
    #(
    .FIFO_WID       (80),
    .FIFO_DEPTH_WID (3),
    .FIFO_DEPTH     (8),
    .REG_OUT        (0)
    )
u2_t2r_ats_prgr_wfifo(
    .clk                (iommu_clk),
    .rstn               (iommu_rstn),
    .wen                (pri_prgr_wen),
    .ren                (pri_prgr_ren),
    .din                (pri_prgr_wdata),
    .dout               (pri_prgr_dout),
    .full               (pri_prgr_full),
    .empty              (pri_prgr_empty)
   );

//pri resp fault
atd_sync_fifo
    #(
    .FIFO_WID       (80),
    .FIFO_DEPTH_WID (3),
    .FIFO_DEPTH     (8),
    .REG_OUT        (0)
    )
u3_t2r_pri_resp_wfifo(
    .clk                (iommu_clk),
    .rstn               (iommu_rstn),
    .wen                (pri_resp_wen_i),
    .ren                (pri_resp_ren),
    .din                (pri_resp_wdata_i),
    .dout               (pri_resp_dout),
    .full               (pri_resp_full_o),
    .empty              (pri_resp_empty)
   );


////////***********************************************************************///////
//
////////***********************************************************************///////
// A legal disconnect completes invalidations. In IDLE there is no live ATC.
// Do not bypass work queued before the initial connection.
assign ats_sync_done_o = ats_sync_done;
assign ats_sync_done = (ats_sync_pending && ats_sync_ack_i) ||
                         ((ats_sync_pending || ats_sync_req_valid) && (t2r_cs == IDLE) &&
                          !atd_t2r_connecting_i && ats_inv_empty && pri_prgr_empty && (inv_outstanding_cnt == 5'd0));

always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        ats_sync_req_valid <= 1'b0;
    else if (ats_inv_wen_i && ats_inv_wdata_i[9:0] == 10'd2)
        ats_sync_req_valid <= 1'b1;
    else if (ats_sync_done || ((t2r_cs == T2R_SYNC_LAST) && atd_t2r_tready_i))
        ats_sync_req_valid <= 1'b0;
    else
        ats_sync_req_valid <= ats_sync_req_valid;
end

always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        ats_sync_pending <= 1'b0;
    else if ((t2r_cs == T2R_SYNC_LAST) && atd_t2r_tready_i && ats_sync_req_valid)
        ats_sync_pending <= 1'b1;
    else if (ats_sync_done)
        ats_sync_pending <= 1'b0;
    else
        ats_sync_pending <= ats_sync_pending;
end


always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        ats_page_ack_valid <= 1'b0;
    else if (ats_page_ack_i)
        ats_page_ack_valid <= 1'b1;
    else if ((t2r_cs == T2R_PG_ACK_LAST) && atd_t2r_tready_i)
        ats_page_ack_valid <= 1'b0;
    else
        ats_page_ack_valid <= ats_page_ack_valid;
end

////////**********************************************************************************************************///////
//atd to acd fsm
////////**********************************************************************************************************///////
assign ats_fault_ren = (t2r_cs == T2R_FAULT_RD) && atd_t2r_tready_i;
// The disconnect requester guarantees ATCs disabled and invalidated (IHI 0088F 4.1.1).
assign ats_inv_ren = ((t2r_cs == T2R_INV_RD) && atd_t2r_tready_i) ||
                     ((t2r_cs == T2R_DISCON_ACK) && !ats_inv_empty);
assign ats_resp_ren = (t2r_cs == T2R_ATS_RD) && atd_t2r_tready_i;
assign pri_prgr_ren = (t2r_cs == T2R_PRI_PRGR_RD) && atd_t2r_tready_i;
assign pri_resp_ren = (t2r_cs == T2R_PRI_RD) && atd_t2r_tready_i;

always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        ats_inv_rdata <= 64'd0;
    else if (ats_inv_ren && atd_t2r_tready_i)
        ats_inv_rdata <= ats_inv_dout[127:64];
    else
        ats_inv_rdata <= ats_inv_rdata;
end

always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        ats_resp_rdata <= 96'd0;
    else if (ats_resp_ren && atd_t2r_tready_i)
        ats_resp_rdata <= ats_resp_dout[113:18];
    else
        ats_resp_rdata <= ats_resp_rdata;
end

always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        pri_prgr_rdata <= 16'd0;
    else if (pri_prgr_ren && atd_t2r_tready_i)
        pri_prgr_rdata <= pri_prgr_dout[79:64];
    else
        pri_prgr_rdata <= pri_prgr_rdata;
end

always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        pri_resp_rdata <= 16'd0;
    else if (pri_resp_ren && atd_t2r_tready_i)
        pri_resp_rdata <= pri_resp_dout[79:64];
    else
        pri_resp_rdata <= pri_resp_rdata;
end

assign inv_token_available = (inv_outstanding_cnt < atd_t2r_tok_inv_gnt_i);
assign inv_req_en = (t2r_cs == T2R_INV_RD) && atd_t2r_tready_i;
assign inv_ack_en = ats_inv_ack_i && (inv_outstanding_cnt != 5'd0);

always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        inv_outstanding_cnt <= 5'd0;
    else if ((t2r_cs == T2R_DISCON_ACK) && atd_t2r_tvalid && atd_t2r_tready_i)
        inv_outstanding_cnt <= 5'd0;
    else if (inv_req_en && !inv_ack_en)
        inv_outstanding_cnt <= inv_outstanding_cnt + 1'b1;
    else if (!inv_req_en && inv_ack_en)
        inv_outstanding_cnt <= inv_outstanding_cnt - 1'b1;
    else
        inv_outstanding_cnt <= inv_outstanding_cnt;
end

always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        t2r_cs <= IDLE;
    else
        t2r_cs <= t2r_ns;
end

always@(*) begin
    if (!iommu_rstn)
        t2r_ns = IDLE;
    else case (t2r_cs)
        IDLE:
            if (atd_t2r_connecting_i)
                t2r_ns = T2R_CONDIS_ACK;
            else
                t2r_ns = IDLE;
        T2R_CONDIS_ACK:
            if (atd_t2r_tready_i)
                t2r_ns = T2R_CONNECTED;
            else
                t2r_ns = T2R_CONDIS_ACK;
        T2R_CONNECTED:
            if (!atd_t2r_connecting_i)
                t2r_ns = T2R_DISCON_ACK;
            else if (ats_page_ack_valid)
                t2r_ns = T2R_PG_ACK_LAST;
            else if (!ats_inv_empty && inv_token_available)
                t2r_ns = T2R_INV_RD;
            else if (ats_sync_req_valid && !pri_prgr_empty)
                t2r_ns = T2R_PRI_PRGR_RD;
            else if (ats_sync_req_valid && ats_inv_empty && (inv_outstanding_cnt == 5'd0) && !ats_sync_pending)
                t2r_ns = T2R_SYNC_LAST;
            else if (!ats_fault_empty)
                t2r_ns = T2R_FAULT_RD;
            else if (!ats_resp_empty)
                t2r_ns = T2R_ATS_RD;
            else if (!pri_prgr_empty)
                t2r_ns = T2R_PRI_PRGR_RD;
            else if (!pri_resp_empty)
                t2r_ns = T2R_PRI_RD;
            else
                t2r_ns = T2R_CONNECTED;
        T2R_INV_RD:
            if (atd_t2r_tready_i)
                t2r_ns = T2R_INV_LAST;
            else
                t2r_ns = T2R_INV_RD;
        T2R_FAULT_RD:
            if (atd_t2r_tready_i && !atd_t2r_connecting_i)
                t2r_ns = T2R_DISCON_ACK;
            else if (atd_t2r_tready_i)
                t2r_ns = T2R_CONNECTED;
            else
                t2r_ns = T2R_FAULT_RD;
        T2R_ATS_RD:
            if (atd_t2r_tready_i)
                t2r_ns = T2R_ATS_LAST;
            else
                t2r_ns = T2R_ATS_RD;
        T2R_PRI_PRGR_RD:
            if (atd_t2r_tready_i)
                t2r_ns = T2R_PRI_PRGR_LAST;
            else
                t2r_ns = T2R_PRI_PRGR_RD;
        T2R_PRI_RD:
            if (atd_t2r_tready_i)
                t2r_ns = T2R_PRI_LAST;
            else
                t2r_ns = T2R_PRI_RD;
        T2R_INV_LAST:
            if (atd_t2r_tready_i && !atd_t2r_connecting_i)
                t2r_ns = T2R_DISCON_ACK;
            else if (atd_t2r_tready_i)
                t2r_ns = T2R_CONNECTED;
            else
                t2r_ns = T2R_INV_LAST;
        T2R_ATS_LAST:
            if (atd_t2r_tready_i && t2r_ats_end && !atd_t2r_connecting_i)
                t2r_ns = T2R_DISCON_ACK;
            else if (atd_t2r_tready_i && t2r_ats_end)
                t2r_ns = T2R_CONNECTED;
            else
                t2r_ns = T2R_ATS_LAST;
        T2R_PRI_PRGR_LAST:
            if (atd_t2r_tready_i && !atd_t2r_connecting_i)
                t2r_ns = T2R_DISCON_ACK;
            else if (atd_t2r_tready_i)
                t2r_ns = T2R_CONNECTED;
            else
                t2r_ns = T2R_PRI_PRGR_LAST;
        T2R_PRI_LAST:
            if (atd_t2r_tready_i && !atd_t2r_connecting_i)
                t2r_ns = T2R_DISCON_ACK;
            else if (atd_t2r_tready_i)
                t2r_ns = T2R_CONNECTED;
            else
                t2r_ns = T2R_PRI_LAST;
        T2R_SYNC_LAST:
            if (atd_t2r_tready_i && !atd_t2r_connecting_i)
                t2r_ns = T2R_DISCON_ACK;
            else if (atd_t2r_tready_i)
                t2r_ns = T2R_CONNECTED;
            else
                t2r_ns = T2R_SYNC_LAST;
        T2R_PG_ACK_LAST:
            if (atd_t2r_tready_i && !atd_t2r_connecting_i)
                t2r_ns = T2R_DISCON_ACK;
            else if (atd_t2r_tready_i)
                t2r_ns = T2R_CONNECTED;
            else
                t2r_ns = T2R_PG_ACK_LAST;
        T2R_DISCON_ACK:
            if (atd_t2r_tvalid && atd_t2r_tready_i)
                t2r_ns = IDLE;
            else
                t2r_ns = T2R_DISCON_ACK;
        default:
            t2r_ns = IDLE;
    endcase
end

assign atd_t2r_link_up_o = atd_t2r_link_up;

always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        atd_t2r_link_up <= 1'b0;
    else if ((t2r_cs == T2R_CONDIS_ACK) && atd_t2r_tready_i)
        atd_t2r_link_up <= 1'b1;
    else if ((t2r_cs == T2R_DISCON_ACK) && atd_t2r_tvalid && atd_t2r_tready_i)
        atd_t2r_link_up <= 1'b0;
    else
        atd_t2r_link_up <= atd_t2r_link_up;
end

always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        t2r_ats_end <= 1'b0;
    else if ((t2r_cs == T2R_ATS_LAST) && atd_t2r_tready_i)
        t2r_ats_end <= ~ t2r_ats_end;
    else if (t2r_cs != T2R_ATS_LAST)
        t2r_ats_end <= 1'b0;
    else
        t2r_ats_end <= t2r_ats_end;
end


assign atd_t2r_tstrb_o = atd_t2r_tkeep;
assign atd_t2r_tkeep_o = atd_t2r_tkeep;
assign atd_t2r_tid_o = 4'd0;

always@(*) begin
    atd_t2r_tkeep = 8'hff;
    case (t2r_cs)
        T2R_CONDIS_ACK,T2R_DISCON_ACK,T2R_FAULT_RD,T2R_PRI_PRGR_LAST,T2R_PRI_LAST:
            atd_t2r_tkeep = 8'h0f;
        T2R_ATS_LAST:
            atd_t2r_tkeep = t2r_ats_end ? 8'h0f : 8'hFF;
        T2R_SYNC_LAST,T2R_PG_ACK_LAST:
            atd_t2r_tkeep = 8'h01;
        default:
            atd_t2r_tkeep = 8'hff;
    endcase
end

always@(*) begin
    if (!iommu_rstn)
        atd_t2r_tvalid = 1'b0;
    else if (t2r_cs == T2R_DISCON_ACK)
        atd_t2r_tvalid = ats_inv_empty;
    else if (t2r_cs == T2R_CONDIS_ACK)
        atd_t2r_tvalid = 1'b1;
    else if (t2r_cs == T2R_FAULT_RD)
        atd_t2r_tvalid = 1'b1;
    else if ((t2r_cs == T2R_INV_RD) || (t2r_cs == T2R_INV_LAST))
        atd_t2r_tvalid = 1'b1;
    else if ((t2r_cs == T2R_ATS_RD) || (t2r_cs == T2R_ATS_LAST))
        atd_t2r_tvalid = 1'b1;
    else if ((t2r_cs == T2R_PRI_PRGR_RD) || (t2r_cs == T2R_PRI_PRGR_LAST))
        atd_t2r_tvalid = 1'b1;
    else if ((t2r_cs == T2R_PRI_RD) || (t2r_cs == T2R_PRI_LAST))
        atd_t2r_tvalid = 1'b1;
    else if ((t2r_cs == T2R_SYNC_LAST) || (t2r_cs == T2R_PG_ACK_LAST))
        atd_t2r_tvalid = 1'b1;
    else
        atd_t2r_tvalid = 1'b0;
end


assign atd_t2r_tvalid_o = atd_t2r_tvalid;
assign atd_t2r_tlast_o = atd_t2r_tlast;
assign atd_t2r_tdata_o = atd_t2r_tdata;

always@(*) begin
    if (!iommu_rstn)
        atd_t2r_tlast = 1'b0;
    else if ((t2r_cs == T2R_CONDIS_ACK) || (t2r_cs == T2R_DISCON_ACK))
        atd_t2r_tlast = 1'b1;
    else if (t2r_cs == T2R_FAULT_RD)
        atd_t2r_tlast = 1'b1;
    else if (t2r_cs == T2R_INV_LAST)
        atd_t2r_tlast = 1'b1;
    else if ((t2r_cs == T2R_ATS_LAST) && t2r_ats_end)
        atd_t2r_tlast = 1'b1;
    else if (t2r_cs == T2R_PRI_PRGR_LAST)
        atd_t2r_tlast = 1'b1;
    else if (t2r_cs == T2R_PRI_LAST)
        atd_t2r_tlast = 1'b1;
    else if ((t2r_cs == T2R_SYNC_LAST) || (t2r_cs == T2R_PG_ACK_LAST))
        atd_t2r_tlast = 1'b1;
    else
        atd_t2r_tlast = 1'b0;
end


assign tok_trans_gnt = (atd_t2r_tok_trans_req_i > MAX_TRANS_TOK_ENC) ? MAX_TRANS_TOK_ENC : atd_t2r_tok_trans_req_i;

always@(*) begin
    if (!iommu_rstn)
        atd_t2r_tdata = 64'd0;
    else if (t2r_cs == T2R_CONDIS_ACK)
        atd_t2r_tdata = {32'd0,7'd0,DTI_ATSv1_OAS,1'b1,tok_trans_gnt, DTI_ATSv1,3'd0,1'b1,CONDIS_ACK};
    else if (t2r_cs == T2R_DISCON_ACK)
        atd_t2r_tdata = 64'd0;
    else if (t2r_cs == T2R_FAULT_RD)
        atd_t2r_tdata = {43'd0,ats_fault_dout[15:12],5'd0,ats_fault_dout[11:0]};
    else if (t2r_cs == T2R_INV_RD)
        atd_t2r_tdata = ats_inv_dout[63:0];
    else if (t2r_cs == T2R_INV_LAST)
        atd_t2r_tdata = ats_inv_rdata;
    else if (t2r_cs == T2R_ATS_RD)
        atd_t2r_tdata = {46'd0,ats_resp_dout[17:0]};
    else if ((t2r_cs == T2R_ATS_LAST) && !t2r_ats_end)
        atd_t2r_tdata = ats_resp_rdata[63:0];
    else if ((t2r_cs == T2R_ATS_LAST) && t2r_ats_end)
        atd_t2r_tdata = {32'd0,ats_resp_rdata[95:64]};
    else if (t2r_cs == T2R_PRI_PRGR_RD)
        atd_t2r_tdata = pri_prgr_dout[63:0];
    else if (t2r_cs == T2R_PRI_PRGR_LAST)
        atd_t2r_tdata = {48'd0,pri_prgr_rdata};
    else if (t2r_cs == T2R_PRI_RD)
        atd_t2r_tdata = pri_resp_dout[63:0];
    else if (t2r_cs == T2R_PRI_LAST)
        atd_t2r_tdata = {48'd0,pri_resp_rdata};
    else if (t2r_cs == T2R_SYNC_LAST)
        atd_t2r_tdata = {60'd0,SYNC_REQ};
    else if (t2r_cs == T2R_PG_ACK_LAST)
        atd_t2r_tdata = {60'd0,PAGE_ACK};
    else
        atd_t2r_tdata = 64'd0;
end



endmodule



