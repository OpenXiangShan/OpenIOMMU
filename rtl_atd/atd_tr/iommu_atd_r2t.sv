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

module iommu_atd_r2t
    (
    input                           iommu_clk,
    input                           iommu_rstn,

    input                           atd_r2t_ats_caps_i,
    //input from pcie-rc dti-ats
    input                           atd_r2t_rvalid_i,
    output                          atd_r2t_rready_o,
    input   [63:0]                  atd_r2t_rdata_i,
    input   [7:0]                   atd_r2t_rstrb_i,
    input   [7:0]                   atd_r2t_rkeep_i,
    input                           atd_r2t_rlast_i,
    input   [3:0]                   atd_r2t_rid_i,

    //DTI_ATS_CONDIS_REQ
    output                          atd_r2t_connecting_o,
    input                           atd_r2t_link_up_i,
    output  [7:0]                   atd_r2t_tok_trans_req_o,
    output  [4:0]                   atd_r2t_tok_inv_gnt_o,

    //DTI_ATS_TRANS_REQ
    //pcie-rc:ats_req to cdw
    output                          ats_req_wen_o,
    output  [191:0]                 ats_req_wdata_o,
    input                           ats_req_full_i,

    //DTI_ATS_PAGE_REQ
    //pcie-rc:page_req to pq
    output                          pri_req_wen_o,
    output  [127:0]                 pri_req_wdata_o,
    input                           pri_req_full_i,

    //DTI_ATS_INV_ACK//pulse signal
    output                          ats_inv_ack_o,

    //DTI_ATS_SYNC_ACK//pulse signal
    output                          ats_sync_ack_o,

    //DTI_ATS_PAGE_RESPACK
    output                          ats_page_respack_o
);

    localparam  logic   [3:0]   DTI_ATSv1   = 4'b0000;
    localparam  logic   [3:0]   DTI_ATSv2   = 4'b0001;
    localparam  logic   [3:0]   DTI_ATSv3   = 4'b0010;

    localparam  logic   [3:0]   CONDIS_REQ  = 4'b0000;
    localparam  logic   [3:0]   TRANS_REQ   = 4'b0010;
    localparam  logic   [3:0]   INV_ACK     = 4'b1100;
    localparam  logic   [3:0]   INV_COMP    = 4'b1100;
    localparam  logic   [3:0]   SYNC_ACK    = 4'B1101;
    localparam  logic   [3:0]   PAGE_REQ    = 4'b1000;
    localparam  logic   [3:0]   PAGE_RESPACK= 4'b1001;

    // FSM states
    enum logic [3:0] {
    IDLE,
    R2T_START_RX,
    R2T_TRANS_REQ_RDY,
    R2T_PAGE_REQ_RDY,
    R2T_INV_RDY,
    R2T_SYNC_RDY,
    R2T_PAGE_RESP_RDY,
    R2T_TRANS_REQ_MID,
    R2T_TRANS_REQ_LAST,
    R2T_PAGE_REQ_LAST
    } r2t_cs,r2t_ns;


    logic   [3:0]                   m_msg_type;
    logic                           state;
    logic                           protocol;
    logic   [3:0]                   vertion;
    logic   [7:0]                   tok_trans_req;
    logic   [3:0]                   tok_inv_gnt;
    logic                           no_trans;
    logic                           atd_r2t_connecting;
    logic   [7:0]                   atd_r2t_tok_trans_req;
    logic   [4:0]                   atd_r2t_tok_inv_gnt;
    logic                           atd_r2t_inv_ack;
    logic                           atd_r2t_sync_ack;
    logic                           atd_r2t_page_respack;

    logic                           atd_r2t_rready;

    logic                           ats_req_wen;
    logic   [63:0]                  ats_req_data_d0;
    logic   [63:0]                  ats_req_data_d1;
    logic   [191:0]                 ats_req_wdata;

    logic                           pri_req_wen;
    logic   [63:0]                  pri_req_data;
    logic   [127:0]                 pri_req_wdata;


////////**********************************************************************************************************///////
//gen signals
////////**********************************************************************************************************///////
assign atd_r2t_connecting_o = atd_r2t_connecting;
assign atd_r2t_tok_trans_req_o = atd_r2t_tok_trans_req;
assign atd_r2t_tok_inv_gnt_o = atd_r2t_tok_inv_gnt;

assign ats_inv_ack_o = atd_r2t_inv_ack;
assign ats_sync_ack_o = atd_r2t_sync_ack && atd_r2t_connecting;
assign ats_page_respack_o = atd_r2t_page_respack;

assign m_msg_type = atd_r2t_rdata_i[3:0];
assign state = atd_r2t_rdata_i[4];
assign protocol = atd_r2t_rdata_i[5];
assign vertion = atd_r2t_rdata_i[11:8];
assign tok_trans_req = atd_r2t_rdata_i[19:12];
assign tok_inv_gnt = atd_r2t_rdata_i[23:20];
assign no_trans = atd_r2t_rdata_i[24];


// In IDLE and START_RX, READY can only acknowledge a CONDIS header.
// This implementation always grants v1. A v2+ NO_TRANS request has SBZ token fields.
always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn) begin
        atd_r2t_connecting    <= 1'b0;
        atd_r2t_tok_trans_req <= 8'd0;
        atd_r2t_tok_inv_gnt   <= 5'd0;
    end else if (((r2t_cs == IDLE) || (r2t_cs == R2T_START_RX)) &&
                 atd_r2t_rvalid_i && atd_r2t_rready) begin
        atd_r2t_connecting <= state;
        if (!state) begin
            atd_r2t_tok_trans_req <= 8'd0;
            atd_r2t_tok_inv_gnt   <= 5'd0;
        end else if (no_trans && (vertion != DTI_ATSv1)) begin
            atd_r2t_tok_trans_req <= 8'd0;
            atd_r2t_tok_inv_gnt   <= 5'd1;
        end else begin
            atd_r2t_tok_trans_req <= tok_trans_req;
            atd_r2t_tok_inv_gnt   <= {1'b0,tok_inv_gnt} + 5'd1;
        end
    end
end

always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        r2t_cs <= IDLE;
    else
        r2t_cs <= r2t_ns;
end

always@(*) begin
    if (!iommu_rstn)
        r2t_ns = IDLE;
    else case (r2t_cs)
        IDLE:
            if (atd_r2t_link_up_i && atd_r2t_connecting)
                r2t_ns = R2T_START_RX;
            else
                r2t_ns = IDLE;
        R2T_START_RX:
            if (!atd_r2t_link_up_i || atd_r2t_rready)
                r2t_ns = IDLE;
            else if (atd_r2t_rvalid_i && !atd_r2t_rlast_i && (m_msg_type == TRANS_REQ))
                r2t_ns = R2T_TRANS_REQ_RDY;
            else if (atd_r2t_rvalid_i && !atd_r2t_rlast_i && (m_msg_type == PAGE_REQ))
                r2t_ns = R2T_PAGE_REQ_RDY;
            else if (atd_r2t_rvalid_i && atd_r2t_rlast_i && (m_msg_type == INV_ACK))
                r2t_ns = R2T_INV_RDY;
            else if (atd_r2t_rvalid_i && atd_r2t_rlast_i && (m_msg_type == SYNC_ACK))
                r2t_ns = R2T_SYNC_RDY;
            else if (atd_r2t_rvalid_i && atd_r2t_rlast_i && (m_msg_type == PAGE_RESPACK))
                r2t_ns = R2T_PAGE_RESP_RDY;
            else
                r2t_ns = R2T_START_RX;
        R2T_TRANS_REQ_RDY:
            if (!atd_r2t_link_up_i)
                r2t_ns = IDLE;
            else if (atd_r2t_rvalid_i && !atd_r2t_rlast_i && !ats_req_full_i)
                r2t_ns = R2T_TRANS_REQ_MID;
            else
                r2t_ns = R2T_TRANS_REQ_RDY;
        R2T_PAGE_REQ_RDY:
            if (!atd_r2t_link_up_i)
                r2t_ns = IDLE;
            else if (atd_r2t_rvalid_i && !atd_r2t_rlast_i && !pri_req_full_i)
                r2t_ns = R2T_PAGE_REQ_LAST;
            else
                r2t_ns = R2T_PAGE_REQ_RDY;
        R2T_INV_RDY:
            if (!atd_r2t_link_up_i)
                r2t_ns = IDLE;
            else if (atd_r2t_rvalid_i && atd_r2t_rlast_i)
                r2t_ns = R2T_START_RX;
            else
                r2t_ns = R2T_INV_RDY;
        R2T_SYNC_RDY:
            if (!atd_r2t_link_up_i)
                r2t_ns = IDLE;
            else if (atd_r2t_rvalid_i && atd_r2t_rlast_i)
                r2t_ns = R2T_START_RX;
            else
                r2t_ns = R2T_SYNC_RDY;
        R2T_PAGE_RESP_RDY:
            if (!atd_r2t_link_up_i)
                r2t_ns = IDLE;
            else if (atd_r2t_rvalid_i && atd_r2t_rlast_i)
                r2t_ns = R2T_START_RX;
            else
                r2t_ns = R2T_PAGE_RESP_RDY;
        R2T_TRANS_REQ_MID:
            if (!atd_r2t_link_up_i)
                r2t_ns = IDLE;
            else if (atd_r2t_rvalid_i && !atd_r2t_rlast_i)
                r2t_ns = R2T_TRANS_REQ_LAST;
            else
                r2t_ns = R2T_TRANS_REQ_MID;
        R2T_TRANS_REQ_LAST:
            if (!atd_r2t_link_up_i)
                r2t_ns = IDLE;
            else if (atd_r2t_rvalid_i && atd_r2t_rlast_i)
                r2t_ns = R2T_START_RX;
            else
                r2t_ns = R2T_TRANS_REQ_LAST;
        R2T_PAGE_REQ_LAST:
            if (!atd_r2t_link_up_i)
                r2t_ns = IDLE;
            else if (atd_r2t_rvalid_i && atd_r2t_rlast_i)
                r2t_ns = R2T_START_RX;
            else
                r2t_ns = R2T_PAGE_REQ_LAST;
        default:
            r2t_ns = IDLE;
    endcase
end

assign atd_r2t_rready_o = atd_r2t_rready;

always@(*) begin
    if (!iommu_rstn)
        atd_r2t_rready = 1'b0;
    else if (atd_r2t_rvalid_i && atd_r2t_rlast_i && (atd_r2t_rkeep_i == 8'h0f) &&
             (m_msg_type == CONDIS_REQ) && protocol &&
             (((r2t_cs == IDLE) && !atd_r2t_link_up_i && !atd_r2t_connecting && state && atd_r2t_ats_caps_i) ||
              ((r2t_cs == R2T_START_RX) && atd_r2t_link_up_i && atd_r2t_connecting && !state)))
        atd_r2t_rready = 1'b1;
    else if ((r2t_cs == R2T_TRANS_REQ_RDY && !ats_req_full_i) || (r2t_cs == R2T_TRANS_REQ_MID) || (r2t_cs == R2T_TRANS_REQ_LAST))
        atd_r2t_rready = 1'b1;
    else if ((r2t_cs == R2T_PAGE_REQ_RDY && !pri_req_full_i) || (r2t_cs == R2T_PAGE_REQ_LAST))
        atd_r2t_rready = 1'b1;
    else if (r2t_cs == R2T_INV_RDY)
        atd_r2t_rready = 1'b1;
    else if (r2t_cs == R2T_SYNC_RDY)
        atd_r2t_rready = 1'b1;
    else if (r2t_cs == R2T_PAGE_RESP_RDY)
        atd_r2t_rready = 1'b1;
    else
        atd_r2t_rready = 1'b0;
end

////////**********************************************************************************************************///////
//get trans_req to cdw module
////////**********************************************************************************************************///////
assign ats_req_wen_o = ats_req_wen;
assign ats_req_wdata_o = ats_req_wdata;


always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        ats_req_wen <= 1'b0;
    else if ((r2t_cs == R2T_TRANS_REQ_LAST) && atd_r2t_rvalid_i && atd_r2t_rready && atd_r2t_rlast_i)
        ats_req_wen <= 1'b1;
    else
        ats_req_wen <= 1'b0;
end

always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        ats_req_data_d0 <= 64'd0;
    else if ((r2t_cs == R2T_TRANS_REQ_RDY) && atd_r2t_rvalid_i && atd_r2t_rready && !atd_r2t_rlast_i)
        ats_req_data_d0 <= atd_r2t_rdata_i;
    else
        ats_req_data_d0 <= ats_req_data_d0;
end

always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        ats_req_data_d1 <= 64'd0;
    else if ((r2t_cs == R2T_TRANS_REQ_MID) && atd_r2t_rvalid_i && atd_r2t_rready && !atd_r2t_rlast_i)
        ats_req_data_d1 <= atd_r2t_rdata_i;
    else
        ats_req_data_d1 <= ats_req_data_d1;
end


always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        ats_req_wdata <= 192'd0;
    else if ((r2t_cs == R2T_TRANS_REQ_LAST) && atd_r2t_rvalid_i && atd_r2t_rready && atd_r2t_rlast_i)
        ats_req_wdata <= {atd_r2t_rdata_i,ats_req_data_d1,ats_req_data_d0};
    else
        ats_req_wdata <= 192'd0;
end


////////**********************************************************************************************************///////
//get pri_req to cdw module
////////**********************************************************************************************************///////
assign pri_req_wen_o = pri_req_wen;
assign pri_req_wdata_o = pri_req_wdata;


always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        pri_req_wen <= 1'b0;
    else if ((r2t_cs == R2T_PAGE_REQ_LAST) && atd_r2t_rvalid_i && atd_r2t_rready && atd_r2t_rlast_i)
        pri_req_wen <= 1'b1;
    else
        pri_req_wen <= 1'b0;
end

always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        pri_req_data <= 64'd0;
    else if ((r2t_cs == R2T_PAGE_REQ_RDY) && atd_r2t_rvalid_i && atd_r2t_rready && !atd_r2t_rlast_i)
        pri_req_data <= atd_r2t_rdata_i;
    else
        pri_req_data <= pri_req_data;
end

always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        pri_req_wdata <= 128'd0;
    else if ((r2t_cs == R2T_PAGE_REQ_LAST) && atd_r2t_rvalid_i && atd_r2t_rready && atd_r2t_rlast_i)
        pri_req_wdata <= {atd_r2t_rdata_i,pri_req_data};
    else
        pri_req_wdata <= 128'd0;
end


////////**********************************************************************************************************///////
//get inv_ack
////////**********************************************************************************************************///////
always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        atd_r2t_inv_ack <= 1'b0;
    else if ((r2t_cs == R2T_INV_RDY) && atd_r2t_rvalid_i && atd_r2t_rready && atd_r2t_rlast_i)
        atd_r2t_inv_ack <= 1'b1;
    else
        atd_r2t_inv_ack <= 1'b0;
end

////////**********************************************************************************************************///////
//get sync_ack
////////**********************************************************************************************************///////
always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        atd_r2t_sync_ack <= 1'b0;
    else if ((r2t_cs == R2T_SYNC_RDY) && atd_r2t_rvalid_i && atd_r2t_rready && atd_r2t_rlast_i)
        atd_r2t_sync_ack <= 1'b1;
    else
        atd_r2t_sync_ack <= 1'b0;
end

////////**********************************************************************************************************///////
//get page_respack
////////**********************************************************************************************************///////
always@(posedge iommu_clk or negedge iommu_rstn) begin
    if (!iommu_rstn)
        atd_r2t_page_respack <= 1'b0;
    else if ((r2t_cs == R2T_PAGE_RESP_RDY) && atd_r2t_rvalid_i && atd_r2t_rready && atd_r2t_rlast_i)
        atd_r2t_page_respack <= 1'b1;
    else
        atd_r2t_page_respack <= 1'b0;
end




endmodule



