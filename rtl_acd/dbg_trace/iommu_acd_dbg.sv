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

module iommu_acd_dbg #(
    parameter   TRANS_QIDX_WIDTH                = iommu_acd_pkg::TRANS_QIDX_WIDTH,
    parameter   TLB_QIDX_WIDTH                  = iommu_acd_pkg::TLB_QIDX_WIDTH,
    parameter type          TRANSLATE_REQ_TYPE              = iommu_acd_pkg::TRANSLATE_REQ_TYPE,
    parameter type          TRANSLATE_ACK_TYPE              = iommu_acd_pkg::TRANSLATE_ACK_TYPE,
    parameter   SPARE_PARAM                     = 0
)(
    input  logic                                            clk,
    input  logic                                            rstn,
    // DBG
    input  logic                                            msg_valid_i,
    output logic                                            msg_ready_o,
    input  logic [63:0]                                     msg_wdata_i,
    output logic                                            msg_valid_o,
    input  logic                                            msg_ready_i,
    output iommu_acd_pkg::MSG_DBG_ACK_TYPE                  msg_data_o,
    output logic                                            msg_last_o,
    // TRANS_UNIT
    output logic                                            dbg_translate_req_valid_o,
    input  logic                                            dbg_translate_req_ready_i,
    output TRANSLATE_REQ_TYPE                               dbg_translate_req_o,
    input  logic                                            dbg_translate_ack_valid_i,
    input  TRANSLATE_ACK_TYPE                               dbg_translate_ack_i,
    input  logic                                            spare_in
);
    localparam  S_IDLE  = 4'b0000;
    localparam  S_REQ   = 4'b0001;
    localparam  S_BUSY  = 4'b0010;
    localparam  S_ACK0  = 4'b1111;
    localparam  S_ACK1  = 4'b1110;

    logic [3:0]         ns, cs;
    logic [63:12]       work_ppn;
    logic               is_superpage;

    logic                                               tr_req_got;
    logic [3:0]                                         incnt;
    logic [63:12]                                       tr_req_iova_vpn_i;
    logic [23:0]                                        tr_req_ctl_did_i;
    logic                                               tr_req_ctl_pv_i;
    logic [19:0]                                        tr_req_ctl_pid_i;
    logic                                               tr_req_ctl_nw_i;
    logic                                               tr_req_ctl_exe_i;
    logic                                               tr_req_ctl_priv_i;
    logic                                               tr_req_ctl_go_i;

    logic [63:0]                                        tr_req_resp_o, tr_req_resp;

//Main Code
//=== incnt
    always@(posedge clk or negedge rstn) begin
        if(~rstn)
            incnt <= 'd0;
        else begin
            if(tr_req_got)
                incnt <= 'd0;
            else if(msg_valid_i & msg_ready_o)
                incnt <= incnt + 'd1;
        end
    end

    assign msg_ready_o = 1'b1;
    assign tr_req_got = msg_valid_i & msg_ready_o & (incnt=='d2);

//=== tr req
    assign tr_req_iova_vpn_i= msg_wdata_i[63:12];
    assign tr_req_ctl_did_i = msg_wdata_i[63:40];
    assign tr_req_ctl_pv_i  = msg_wdata_i[32];
    assign tr_req_ctl_pid_i = msg_wdata_i[31:12];
    assign tr_req_ctl_nw_i  = msg_wdata_i[3];
    assign tr_req_ctl_exe_i = msg_wdata_i[2];
    assign tr_req_ctl_priv_i= msg_wdata_i[1];
    assign tr_req_ctl_go_i  = tr_req_got;
    always@(posedge clk or negedge rstn) begin
        if(~rstn)
            dbg_translate_req_o <= 'd0;
        else begin
            if(msg_valid_i & msg_ready_o) begin
                if(incnt=='d0) begin
                    dbg_translate_req_o.idx             <= {1'b1,  TRANS_QIDX_WIDTH'(0)};
                    dbg_translate_req_o.priv            <= 'd0;
                    dbg_translate_req_o.ext             <= 'd0;
                    dbg_translate_req_o.wr              <= 'd0;
                    dbg_translate_req_o.is_translated   <= 'd0;
                    dbg_translate_req_o.process_id_valid<= 'd0;
                    dbg_translate_req_o.process_id      <= 'd0;
                    dbg_translate_req_o.device_id       <= 'd0;
                    dbg_translate_req_o.va              <= 'd0;
                end
                else if(incnt=='d1) begin
                    dbg_translate_req_o.idx             <= {1'b1,  TRANS_QIDX_WIDTH'(0)};
                    dbg_translate_req_o.priv            <= 'd0;
                    dbg_translate_req_o.ext             <= 'd0;
                    dbg_translate_req_o.wr              <= 'd0;
                    dbg_translate_req_o.is_translated   <= 'd0;
                    dbg_translate_req_o.process_id_valid<= 'd0;
                    dbg_translate_req_o.process_id      <= 'd0;
                    dbg_translate_req_o.device_id       <= 'd0;
                    dbg_translate_req_o.va              <= tr_req_iova_vpn_i;
                end
                else if(incnt=='d2) begin
                    dbg_translate_req_o.idx             <= {1'b1,  TRANS_QIDX_WIDTH'(0)};
                    dbg_translate_req_o.priv            <= tr_req_ctl_priv_i;
                    dbg_translate_req_o.ext             <= tr_req_ctl_exe_i;
                    dbg_translate_req_o.wr              <= tr_req_ctl_nw_i;
                    dbg_translate_req_o.is_translated   <= 'd0;
                    dbg_translate_req_o.process_id_valid<= tr_req_ctl_pv_i;
                    dbg_translate_req_o.process_id      <= tr_req_ctl_pid_i;
                    dbg_translate_req_o.device_id       <= tr_req_ctl_did_i;
                    dbg_translate_req_o.va              <= dbg_translate_req_o.va;
                end
            end
        end
    end

//=== FSM
// FSM-Stage1
    always@(posedge clk or negedge rstn) begin
        if(~rstn)
            cs <= S_IDLE;
        else
            cs <= ns;
    end
// FSM-Stage2
    always@(*) begin
        ns = cs;
        case(cs)
        S_IDLE: begin
            if(tr_req_ctl_go_i)
                ns = S_REQ;
            else
                ns = S_IDLE;
        end
        S_REQ:  begin
            if(dbg_translate_req_ready_i)
                ns = S_BUSY;
            else
                ns = S_REQ;
        end
        S_BUSY: begin
            if(dbg_translate_ack_valid_i)
                ns = S_ACK0;
            else
                ns = S_BUSY;
        end
        S_ACK0: begin
            if(msg_ready_i)
                ns = S_ACK1;
            else
                ns = S_ACK0;
        end
        S_ACK1: begin
            if(msg_ready_i)
                ns = S_IDLE;
            else
                ns = S_ACK1;
        end
        default: ns = cs;
        endcase
    end
// FSM-Stage3
// translate_req
    always@(posedge clk or negedge rstn) begin
        if(~rstn) begin
            dbg_translate_req_valid_o   <= 1'b0;
//            dbg_translate_req_o         <= 'd0;
        end
        else begin
            if(cs==S_REQ & ns==S_BUSY)
                dbg_translate_req_valid_o   <= 1'b0;
            else if(cs==S_IDLE & ns==S_REQ) begin
                dbg_translate_req_valid_o               <= 1'b1;
            end
        end
    end

//=== translate_ack
    assign is_superpage = !dbg_translate_ack_i.mrif && (dbg_translate_ack_i.trange != 3'b000) &&
                          (dbg_translate_ack_i.trange != 3'b111);
    assign work_ppn = !is_superpage ? dbg_translate_ack_i.pa :
                      (dbg_translate_ack_i.trange==3'b100) ? {dbg_translate_ack_i.pa[63:16],                               4'b0111} : // 64K
                      (dbg_translate_ack_i.trange==3'b001) ? {dbg_translate_ack_i.pa[63:21],                        9'b0_1111_1111} : // 2M
                      (dbg_translate_ack_i.trange==3'b101) ? {dbg_translate_ack_i.pa[63:22],                      10'b01_1111_1111} : // 4M
                      (dbg_translate_ack_i.trange==3'b010) ? {dbg_translate_ack_i.pa[63:30],            18'b01_1111_1111_1111_1111} : // 1G
                      (dbg_translate_ack_i.trange==3'b110) ? {dbg_translate_ack_i.pa[63:32],          20'b0111_1111_1111_1111_1111} : // 4G
                      (dbg_translate_ack_i.trange==3'b011) ? {dbg_translate_ack_i.pa[63:39], 27'b011_1111_1111_1111_1111_1111_1111} : dbg_translate_ack_i.pa;
    assign tr_req_resp_o = {
                            4'd0,                                               // custom
                            6'd0,                                               // reserved
                            work_ppn[55:12],                                    // PPN
                            is_superpage,                                       // S
                            dbg_translate_ack_i.pbmt,                           // PBMT
                            6'd0,                                               // reserved
                            {dbg_translate_ack_i.resp==2'b11 ? 1'b1 : 1'b0}     // fault
                            };
    always@(posedge clk or negedge rstn) begin
        if(~rstn)
            tr_req_resp <= 'd0;
        else if(dbg_translate_ack_valid_i)
            tr_req_resp <= tr_req_resp_o;
    end

    always@(posedge clk or negedge rstn) begin
        if(~rstn) begin
            msg_valid_o <= 1'b0;
            msg_data_o  <= 'd0;
            msg_last_o  <= 1'b0;
        end
        else begin
            if(ns==S_ACK0 | ns==S_ACK1)
                msg_valid_o <= 1'b1;
            else
                msg_valid_o <= 1'b0;

            if(ns==S_ACK0)
                msg_data_o  <= {60'd0, iommu_acd_pkg::MSGCODE_DBG};
            else if(ns==S_ACK1)
                msg_data_o  <= tr_req_resp;

            if(ns==S_ACK1)
                msg_last_o  <= 1'b1;
            else
                msg_last_o  <= 1'b0;
        end
    end

endmodule
