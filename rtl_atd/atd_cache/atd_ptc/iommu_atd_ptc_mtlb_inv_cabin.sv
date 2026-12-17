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

module iommu_atd_ptc_mtlb_inv_cabin #(
    parameter   CACHE_TYPE                  = 0, // 0:DDTC, 1:PDTC
    parameter type          INVALID_REQ_TYPE            = iommu_atd_cache_pkg::INVALID_REQ_TYPE,
    parameter type          BANK_INV_REQ_TYPE           = iommu_atd_cache_pkg::s2ptc_bank_inv_req_t,
    parameter type          BANK_INV_ACK_TYPE           = iommu_atd_cache_pkg::s2ptc_bank_inv_ack_t,
    parameter   CABIN_IDX_WIDTH             = iommu_atd_cache_pkg::S2PTC_CABIN_INV_IDX_WIDTH,
    parameter   BANK_L0_IDX_WIDTH           = iommu_atd_cache_pkg::S2PTC_BANK_L0_IDX_WIDTH,
    parameter   BANK_L1_IDX_WIDTH           = iommu_atd_cache_pkg::S2PTC_BANK_L1_IDX_WIDTH,
    parameter   BANK_L2_IDX_WIDTH           = iommu_atd_cache_pkg::S2PTC_BANK_L2_IDX_WIDTH,
    parameter   BANK_L3_IDX_WIDTH           = iommu_atd_cache_pkg::S2PTC_BANK_L3_IDX_WIDTH,
    parameter   BANK_L4_IDX_WIDTH           = iommu_atd_cache_pkg::S2PTC_BANK_L4_IDX_WIDTH,
    parameter   BANK_L0_SET_IDX_WIDTH       = iommu_atd_cache_pkg::S2PTC_BANK_L0_SET_IDX_WIDTH,
    parameter   BANK_L1_SET_IDX_WIDTH       = iommu_atd_cache_pkg::S2PTC_BANK_L1_SET_IDX_WIDTH,
    parameter   BANK_L2_SET_IDX_WIDTH       = iommu_atd_cache_pkg::S2PTC_BANK_L2_SET_IDX_WIDTH,
    parameter   BANK_L3_SET_IDX_WIDTH       = iommu_atd_cache_pkg::S2PTC_BANK_L3_SET_IDX_WIDTH,
    parameter   BANK_L4_SET_IDX_WIDTH       = iommu_atd_cache_pkg::S2PTC_BANK_L4_SET_IDX_WIDTH,
    parameter   BANK_L0_NUM                 = 2**BANK_L0_IDX_WIDTH,
    parameter   BANK_L1_NUM                 = 2**BANK_L1_IDX_WIDTH,
    parameter   BANK_L2_NUM                 = 2**BANK_L2_IDX_WIDTH,
    parameter   BANK_L3_NUM                 = 2**BANK_L3_IDX_WIDTH,
    parameter   BANK_L4_NUM                 = 2**BANK_L4_IDX_WIDTH,
    parameter   BANK_L0_SET_NUM             = 2**BANK_L0_SET_IDX_WIDTH,
    parameter   BANK_L1_SET_NUM             = 2**BANK_L1_SET_IDX_WIDTH,
    parameter   BANK_L2_SET_NUM             = 2**BANK_L2_SET_IDX_WIDTH,
    parameter   BANK_L3_SET_NUM             = 2**BANK_L3_SET_IDX_WIDTH,
    parameter   BANK_L4_SET_NUM             = 2**BANK_L4_SET_IDX_WIDTH,
    parameter   SPARE_PARAM                 = 0
)(
// IO
    input  logic                                        clk,
    input  logic                                        rstn,
    // IDX
    input  logic [CABIN_IDX_WIDTH-1:0]                  cabin_idx,
    // INV INPUT
    input  logic                                        inv_req_valid_i,
    input  INVALID_REQ_TYPE                             inv_req_i,
    // INV OUTPUT
    output logic                                        inv_ack_valid_o,
    input  logic                                        inv_ack_ready_i,
    output INVALID_REQ_TYPE                             inv_ack_o,
    // BANK REQ                                         
    output logic [4:0]                                  inv2bank_req_valid_o,   // [0]: BANK_L0, [1]: BANK_L1, [2]:BANK_L2
    input  logic [4:0]                                  inv2bank_req_ready_i,
    output BANK_INV_REQ_TYPE [4:0]                      inv2bank_req_o,
    // BANK ACK                                         
    input  logic [4:0]                                  bank2inv_ack_valid_i,
    input  BANK_INV_ACK_TYPE [4:0]                      bank2inv_ack_i,
    // INV TO MICRO TLB
    output logic                                        inv_req_valid_o,
    input  logic                                        inv_req_ready_i,
    output INVALID_REQ_TYPE                             inv_req_o,
    // VALID OUT
    output logic                                        valid_o,
    //
    input  logic                                        spare_in
);
//=== Declare
    localparam MAX_BANK_IDX_WIDTH_0 = (BANK_L0_IDX_WIDTH > BANK_L1_IDX_WIDTH) ? BANK_L0_IDX_WIDTH : BANK_L1_IDX_WIDTH;
    localparam MAX_BANK_IDX_WIDTH_1 = (BANK_L2_IDX_WIDTH > BANK_L3_IDX_WIDTH) ? BANK_L2_IDX_WIDTH : BANK_L3_IDX_WIDTH;
    localparam MAX_BANK_IDX_WIDTH_2 =  BANK_L4_IDX_WIDTH;
    localparam MAX_BANK_IDX_WIDTH_01= (MAX_BANK_IDX_WIDTH_0 > MAX_BANK_IDX_WIDTH_1) ? MAX_BANK_IDX_WIDTH_0 : MAX_BANK_IDX_WIDTH_1;
    localparam MAX_BANK_IDX_WIDTH   = (MAX_BANK_IDX_WIDTH_2 > MAX_BANK_IDX_WIDTH_01)? MAX_BANK_IDX_WIDTH_2 : MAX_BANK_IDX_WIDTH_01;
    
    localparam MAX_BANK_SET_IDX_WIDTH_0 = (BANK_L0_SET_IDX_WIDTH > BANK_L1_SET_IDX_WIDTH) ? BANK_L0_SET_IDX_WIDTH : BANK_L1_SET_IDX_WIDTH;
    localparam MAX_BANK_SET_IDX_WIDTH_1 = (BANK_L2_SET_IDX_WIDTH > BANK_L3_SET_IDX_WIDTH) ? BANK_L2_SET_IDX_WIDTH : BANK_L3_SET_IDX_WIDTH;
    localparam MAX_BANK_SET_IDX_WIDTH_2 =  BANK_L4_SET_IDX_WIDTH;
    localparam MAX_BANK_SET_IDX_WIDTH_01= (MAX_BANK_SET_IDX_WIDTH_0 > MAX_BANK_SET_IDX_WIDTH_1) ? MAX_BANK_SET_IDX_WIDTH_0 : MAX_BANK_SET_IDX_WIDTH_1;
    localparam MAX_BANK_SET_IDX_WIDTH   = (MAX_BANK_SET_IDX_WIDTH_2 > MAX_BANK_SET_IDX_WIDTH_01)? MAX_BANK_SET_IDX_WIDTH_2 : MAX_BANK_SET_IDX_WIDTH_01;
    
    localparam S_IDLE = 4'b000;
    localparam S_TAG  = 4'b001;
    localparam S_ALL  = 4'b111;
    localparam S_ACK  = 4'b110;
    localparam S_FTLB = 4'b010;
    localparam S_WAIT = 4'b100;
    localparam S_NOP  = 4'b101;

    logic [3:0]                                         cs, ns;
    INVALID_REQ_TYPE                                    req;

    logic                                               idx_gv;
    logic [15:0]                                        idx_gscid;
    logic [19:0]                                        idx_pscid;
    logic [63:12]                                       idx_addr;
    logic [4:0] [MAX_BANK_IDX_WIDTH+MAX_BANK_SET_IDX_WIDTH-1:0] idx;
    logic [BANK_L0_IDX_WIDTH+BANK_L0_SET_IDX_WIDTH-1:0] idx_l0;
    logic [BANK_L1_IDX_WIDTH+BANK_L1_SET_IDX_WIDTH-1:0] idx_l1;
    logic [BANK_L2_IDX_WIDTH+BANK_L2_SET_IDX_WIDTH-1:0] idx_l2;
    logic [BANK_L3_IDX_WIDTH+BANK_L3_SET_IDX_WIDTH-1:0] idx_l3;
    logic [BANK_L4_IDX_WIDTH+BANK_L4_SET_IDX_WIDTH-1:0] idx_l4;

    logic [4:0]                                         inv2bank_req_valid;   // [0]: BANK_L0, [1]: BANK_L1, [2]:BANK_L2, [3]:BANK_512G
    logic [4:0]                                         inv2bank_req_ready;
    BANK_INV_REQ_TYPE [4:0]                             inv2bank_req;

    logic                                               inv_in_is_gvma_with_gv_av;
    logic                                               inv_in_is_vma_with_gv_av_pv;
    logic [4:0] [MAX_BANK_SET_IDX_WIDTH:0]              inv_all_cnt;
    logic [4:0]                                         inv_all_cnt_finish;
    logic [4:0] [MAX_BANK_SET_IDX_WIDTH:0]              inv_all_cnt_thr;

    logic [4:0]                                         inv_ack_got_flag;

    logic [1:0]                                         w2c_cnt;    // wait 2 cycle before send inv_req to microTLB, cause a hit-lkp 2cycles after inv may cause a invalid entry updated to microTLB

    logic                                               inv_in_is_nop;

//=== MainCode
//=== FSM Stage 1
    always@(posedge clk or negedge rstn) begin
        if(~rstn)
            cs <= S_IDLE;
        else
            cs <= ns;
    end

//=== FSM Stage 2
    assign inv_in_is_gvma_with_gv_av    = (inv_req_i.itype==2'b11) & inv_req_i.dv_gv & inv_req_i.av;
    assign inv_in_is_vma_with_gv_av_pv  = (inv_req_i.itype==2'b01) & inv_req_i.dv_gv & inv_req_i.av & inv_req_i.pscv;
    assign inv_in_is_nop                = (CACHE_TYPE=='d0 & (inv_req_i.itype==2'b00 | inv_req_i.itype==2'b01 | inv_req_i.itype==2'b10)) |
                                          (CACHE_TYPE=='d1 & (inv_req_i.itype==2'b00 | inv_req_i.itype==2'b01 | inv_req_i.itype==2'b11));

    always@(*) begin
        ns = cs;
        case(cs)
        S_IDLE  : begin
            if(~inv_req_valid_i)
                ns = S_IDLE;
            else begin
                if(inv_in_is_nop) begin
                    ns = S_NOP;
                end
                else if((inv_in_is_gvma_with_gv_av & CACHE_TYPE==0) | (inv_in_is_vma_with_gv_av_pv & CACHE_TYPE==1)) begin
                    ns = S_TAG;
                end
                else begin
                    ns = S_ALL;
                end
            end
        end
        S_NOP: begin
            ns = S_ACK;
        end
        S_TAG: begin
            if(&inv_all_cnt_finish)
                ns = S_WAIT;
            else
                ns = S_TAG;
        end
        S_ALL: begin
            if(&inv_all_cnt_finish)
                ns = S_WAIT;
            else
                ns = S_ALL;
        end
        S_ACK   : begin
            if(~inv_ack_ready_i)
                ns = S_ACK;
            else
                ns = S_IDLE;
        end
        S_FTLB  : begin
            if(~inv_req_ready_i)
                ns = S_FTLB;
            else
                ns = S_ACK;
        end
        S_WAIT  : begin
            if(w2c_cnt=='d2)
                ns = S_FTLB;
            else
                ns = S_WAIT;
        end
        default : ns = S_IDLE;
        endcase
    end

//=== FSM Stage 3
//=== valid_o
    always@(posedge clk or negedge rstn) begin
        if(~rstn) begin
            valid_o <= 1'b0;
            req     <= 'd0;
        end
        else begin
            if(cs==S_ACK & ns!=S_ACK) begin
                valid_o <= 1'b0;
                req     <= req;
            end
            else if(cs==S_IDLE & ns!=S_IDLE) begin
                valid_o <= 1'b1;
                req     <= inv_req_i;
            end
        end
    end

//=== inv_all_cnt
    assign inv_all_cnt_thr[0]    = (cs==S_ALL) ? {1'b1, BANK_L0_SET_IDX_WIDTH'(0)} : 'd1;
    assign inv_all_cnt_thr[1]    = (cs==S_ALL) ? {1'b1, BANK_L1_SET_IDX_WIDTH'(0)} : 'd1;
    assign inv_all_cnt_thr[2]    = (cs==S_ALL) ? {1'b1, BANK_L2_SET_IDX_WIDTH'(0)} : 'd1;
    assign inv_all_cnt_thr[3]    = (cs==S_ALL) ? {1'b1, BANK_L3_SET_IDX_WIDTH'(0)} : 'd1;
    assign inv_all_cnt_thr[4]    = (cs==S_ALL) ? {1'b1, BANK_L4_SET_IDX_WIDTH'(0)} : 'd1;

    assign inv_all_cnt_finish[0] = inv_all_cnt[0] >= inv_all_cnt_thr[0];
    assign inv_all_cnt_finish[1] = inv_all_cnt[1] >= inv_all_cnt_thr[1];
    assign inv_all_cnt_finish[2] = inv_all_cnt[2] >= inv_all_cnt_thr[2];
    assign inv_all_cnt_finish[3] = inv_all_cnt[3] >= inv_all_cnt_thr[3];
    assign inv_all_cnt_finish[4] = inv_all_cnt[4] >= inv_all_cnt_thr[4];

genvar ii;
generate
    for(ii=0; ii<=4; ii++) begin : inv_all_cnt_gen
        always@(posedge clk or negedge rstn) begin
            if(~rstn)
                inv_all_cnt[ii] <= 'd0;
            else begin
                if(cs!=S_ACK && ns==S_ACK)
                    inv_all_cnt[ii] <= 'd0;
                else if((ns==S_ALL | ns==S_TAG) & ~inv_all_cnt_finish[ii] & inv2bank_req_ready[ii])
                    inv_all_cnt[ii] <= inv_all_cnt[ii] + 'd1;
            end
        end
    end
endgenerate


//=== BANK_REQ
genvar kk;
generate
    for(kk=0; kk<=4; kk++) begin : inv2bank_req_valid_gen
        always@(posedge clk or negedge rstn) begin
            if(~rstn) begin
                inv2bank_req_valid[kk] <= 'd0;
            end
            else begin
                if(ns==S_ALL | ns==S_TAG) begin
                    if(inv2bank_req_valid[kk] & ~inv2bank_req_ready[kk])
                        inv2bank_req_valid[kk] <= 1'b1;
                    else if(cs==S_IDLE)
                        inv2bank_req_valid[kk] <= 1'b1;
                    else if(inv_all_cnt[kk] < inv_all_cnt_thr[kk]-'d1)
                        inv2bank_req_valid[kk] <= 1'b1;
                    else
                        inv2bank_req_valid[kk] <= 1'b0;
                end
                else begin
                    inv2bank_req_valid[kk] <= 1'b0;
                end
//                else if(ns==S_TAG) begin
//                    if(~inv2bank_req_ready[kk])
//                        inv2bank_req_valid[kk] <= 1'b1;
//                    else
//                        inv2bank_req_valid[kk] <= 1'b0;
//                end
            end
        end

        assign inv2bank_req_valid_o[kk] = inv2bank_req_valid[kk];
        assign inv2bank_req_ready[kk]   = inv2bank_req_ready_i[kk];
    end

endgenerate

    assign inv2bank_req[0].bank_set_idx = (cs==S_ALL) ? inv_all_cnt[0][MAX_BANK_SET_IDX_WIDTH-1:0] : {{(MAX_BANK_SET_IDX_WIDTH-BANK_L0_SET_IDX_WIDTH){1'b0}}, idx_l0[BANK_L0_SET_IDX_WIDTH-1:0]};
    assign inv2bank_req[1].bank_set_idx = (cs==S_ALL) ? inv_all_cnt[1][MAX_BANK_SET_IDX_WIDTH-1:0] : {{(MAX_BANK_SET_IDX_WIDTH-BANK_L1_SET_IDX_WIDTH){1'b0}}, idx_l1[BANK_L1_SET_IDX_WIDTH-1:0]};
    assign inv2bank_req[2].bank_set_idx = (cs==S_ALL) ? inv_all_cnt[2][MAX_BANK_SET_IDX_WIDTH-1:0] : {{(MAX_BANK_SET_IDX_WIDTH-BANK_L2_SET_IDX_WIDTH){1'b0}}, idx_l2[BANK_L2_SET_IDX_WIDTH-1:0]};
    assign inv2bank_req[3].bank_set_idx = (cs==S_ALL) ? inv_all_cnt[3][MAX_BANK_SET_IDX_WIDTH-1:0] : {{(MAX_BANK_SET_IDX_WIDTH-BANK_L3_SET_IDX_WIDTH){1'b0}}, idx_l3[BANK_L3_SET_IDX_WIDTH-1:0]};
    assign inv2bank_req[4].bank_set_idx = (cs==S_ALL) ? inv_all_cnt[4][MAX_BANK_SET_IDX_WIDTH-1:0] : {{(MAX_BANK_SET_IDX_WIDTH-BANK_L4_SET_IDX_WIDTH){1'b0}}, idx_l4[BANK_L4_SET_IDX_WIDTH-1:0]};
    
    assign inv2bank_req[0].bank_idx_val = (cs!=S_ALL);
    assign inv2bank_req[1].bank_idx_val = (cs!=S_ALL);
    assign inv2bank_req[2].bank_idx_val = (cs!=S_ALL);
    assign inv2bank_req[3].bank_idx_val = (cs!=S_ALL);
    assign inv2bank_req[4].bank_idx_val = (cs!=S_ALL);

    assign inv2bank_req[0].bank_idx     = {{(MAX_BANK_IDX_WIDTH-BANK_L0_IDX_WIDTH){1'b0}}, idx_l0[BANK_L0_IDX_WIDTH+BANK_L0_SET_IDX_WIDTH-1:BANK_L0_SET_IDX_WIDTH]};
    assign inv2bank_req[1].bank_idx     = {{(MAX_BANK_IDX_WIDTH-BANK_L1_IDX_WIDTH){1'b0}}, idx_l1[BANK_L1_IDX_WIDTH+BANK_L1_SET_IDX_WIDTH-1:BANK_L1_SET_IDX_WIDTH]};
    assign inv2bank_req[2].bank_idx     = {{(MAX_BANK_IDX_WIDTH-BANK_L2_IDX_WIDTH){1'b0}}, idx_l2[BANK_L2_IDX_WIDTH+BANK_L2_SET_IDX_WIDTH-1:BANK_L2_SET_IDX_WIDTH]};
    assign inv2bank_req[3].bank_idx     = {{(MAX_BANK_IDX_WIDTH-BANK_L3_IDX_WIDTH){1'b0}}, idx_l3[BANK_L3_IDX_WIDTH+BANK_L3_SET_IDX_WIDTH-1:BANK_L3_SET_IDX_WIDTH]};
    assign inv2bank_req[4].bank_idx     = {{(MAX_BANK_IDX_WIDTH-BANK_L4_IDX_WIDTH){1'b0}}, idx_l4[BANK_L4_IDX_WIDTH+BANK_L4_SET_IDX_WIDTH-1:BANK_L4_SET_IDX_WIDTH]};

    assign inv2bank_req[0].req          = req;
    assign inv2bank_req[1].req          = req;
    assign inv2bank_req[2].req          = req;
    assign inv2bank_req[3].req          = req;
    assign inv2bank_req[4].req          = req;
    
    assign inv2bank_req_o[0]            = inv2bank_req[0];
    assign inv2bank_req_o[1]            = inv2bank_req[1];
    assign inv2bank_req_o[2]            = inv2bank_req[2];
    assign inv2bank_req_o[3]            = inv2bank_req[3];
    assign inv2bank_req_o[4]            = inv2bank_req[4];


//=== INV ACK
    always@(posedge clk or negedge rstn) begin
        if(~rstn) begin
            inv_ack_valid_o <= 1'b0;
            inv_ack_o       <= 'd0;
        end
        else begin
            if(inv_ack_valid_o) begin
                if(~inv_ack_ready_i)
                    inv_ack_valid_o <= 1'b1;
                else
                    inv_ack_valid_o <= 1'b0;
            end
            else begin
                if(cs!=S_ACK && ns==S_ACK) begin
                    inv_ack_valid_o     <= 1'b1;
                    inv_ack_o.idx       <= req.idx;
                    inv_ack_o.itype     <= 'd0;
                    inv_ack_o.dv_gv     <= 'd0;
                    inv_ack_o.did_gscid <= 'd0;
                    inv_ack_o.pscv      <= 'd0;
                    inv_ack_o.pid_pscid <= 'd0;
                    inv_ack_o.av        <= 'd0;
                    inv_ack_o.addr      <= 'd0;
                end
            end
        end
    end


//=== INV REQ TO Microtlb
    always@(posedge clk or negedge rstn) begin
        if(~rstn) begin
            inv_req_valid_o <= 'd0;
            inv_req_o       <= 'd0;
        end
        else begin
            if(ns==S_FTLB) begin
                inv_req_valid_o <= 1'b1;
                inv_req_o       <= req;
            end
            else begin
                inv_req_valid_o <= 1'b0;
            end
        end
    end


//=== W2C
    always@(posedge clk or negedge rstn) begin
        if(~rstn) begin
            inv_ack_got_flag <= 'd0;
        end
        else begin
            if(ns == S_IDLE) begin
                inv_ack_got_flag <= 'd0;
            end
            else begin
                for(int unsigned iagf=0; iagf<=4; iagf++) begin
                    if(bank2inv_ack_valid_i[iagf])
                        inv_ack_got_flag[iagf] <= 1'b1;
                end
            end
        end
    end
    always@(posedge clk or negedge rstn) begin
        if(~rstn)
            w2c_cnt <= 'd0;
        else if((ns==S_WAIT) & (&inv_ack_got_flag))
            w2c_cnt <= w2c_cnt+'d1;
        else
            w2c_cnt <= 'd0;
    end


//=== IDX inst
generate
    if(CACHE_TYPE==0) begin : s2ptc_idx_gen
        assign idx_gv       = 1'b1;
        assign idx_gscid    = req.did_gscid[15:0];
        assign idx_pscid    = 'd0;
        assign idx_addr     = req.addr;
        assign idx_l0 = idx[0][BANK_L0_IDX_WIDTH+BANK_L0_SET_IDX_WIDTH-1:0];
        assign idx_l1 = idx[1][BANK_L1_IDX_WIDTH+BANK_L1_SET_IDX_WIDTH-1:0];
        assign idx_l2 = idx[2][BANK_L2_IDX_WIDTH+BANK_L2_SET_IDX_WIDTH-1:0];
        assign idx_l3 = idx[3][BANK_L3_IDX_WIDTH+BANK_L3_SET_IDX_WIDTH-1:0];
        assign idx_l4 = idx[4][BANK_L4_IDX_WIDTH+BANK_L4_SET_IDX_WIDTH-1:0];
    end
    else begin : s1ptc_idx_gen
        assign idx_gv       = req.dv_gv;
        assign idx_gscid    = req.did_gscid[15:0];
        assign idx_pscid    = req.pid_pscid;
        assign idx_addr     = req.addr;
        assign idx_l0 = idx[0][BANK_L0_IDX_WIDTH+BANK_L0_SET_IDX_WIDTH-1:0];
        assign idx_l1 = idx[1][BANK_L1_IDX_WIDTH+BANK_L1_SET_IDX_WIDTH-1:0];
        assign idx_l2 = idx[2][BANK_L2_IDX_WIDTH+BANK_L2_SET_IDX_WIDTH-1:0];
        assign idx_l3 = idx[3][BANK_L3_IDX_WIDTH+BANK_L3_SET_IDX_WIDTH-1:0];
        assign idx_l4 = idx[4][BANK_L4_IDX_WIDTH+BANK_L4_SET_IDX_WIDTH-1:0];
    end
endgenerate

genvar idxg;
generate
    for(idxg=0; idxg<=4; idxg++) begin : inv_idx_gen
        iommu_atd_ptc_mtlb_idx #(
        .CACHE_TYPE     (CACHE_TYPE                                 ), // 0:S2PTC, 1:S1PTC
        .IDX_WIDTH      (MAX_BANK_IDX_WIDTH+MAX_BANK_SET_IDX_WIDTH  ) // = 7
        ) U_idx_gen(
        .gv             (idx_gv                     ),
        .gscid          (idx_gscid                  ),
        .pscid          (idx_pscid                  ),
        .addr           (idx_addr                   ),
        .lvl            (3'(idxg)                   ),
        .idx            (idx[idxg]                  )
        );
    end
endgenerate



endmodule
