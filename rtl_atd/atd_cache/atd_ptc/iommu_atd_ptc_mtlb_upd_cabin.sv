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

module iommu_atd_ptc_mtlb_upd_cabin #(
    parameter   CACHE_TYPE                  = 0, // 0:DDTC, 1:PDTC
    parameter type          UPDATE_REQ_TYPE             = iommu_atd_cache_pkg::s2ptc_update_req_t,
    parameter type          BANK_UPD_REQ_TYPE           = iommu_atd_cache_pkg::s2ptc_bank_upd_req_t,
    parameter type          BANK_UPD_ACK_TYPE           = iommu_atd_cache_pkg::s2ptc_bank_upd_ack_t,
    parameter   CABIN_IDX_WIDTH             = iommu_atd_cache_pkg::S2PTC_CABIN_UPD_IDX_WIDTH,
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
    // UPD INPUT
    input  logic                                        upd_req_valid_i,
    input  UPDATE_REQ_TYPE                              upd_req_i,
    // UPD OUTPUT
    output logic                                        upd_ack_valid_o,
    input  logic                                        upd_ack_ready_i,
    output UPDATE_REQ_TYPE                              upd_ack_o,
    // BANK REQ                                         
    output logic [4:0]                                  upd2bank_req_valid_o,   // [0]: BANK_L0, [1]: BANK_L1, [2]:BANK_L2
    input  logic [4:0]                                  upd2bank_req_ready_i,
    output BANK_UPD_REQ_TYPE [4:0]                      upd2bank_req_o,
    // BANK ACK                                         
    input  logic [4:0]                                  bank2upd_ack_valid_i,
    input  BANK_UPD_ACK_TYPE [4:0]                      bank2upd_ack_i,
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
    localparam S_L0   = 4'b001;
    localparam S_L1   = 4'b010;
    localparam S_L2   = 4'b011;
    localparam S_L3   = 4'b100;
    localparam S_L4   = 4'b101;
    localparam S_ACK  = 4'b110;

    logic [3:0]                                         cs, ns;
    UPDATE_REQ_TYPE                                     req;

    logic [63:12]                                       idx_addr;
    logic                                               idx_gv;
    logic [15:0]                                        idx_gscid;
    logic [19:0]                                        idx_pscid;
    logic [2:0]                                         idx_lvl;
    logic [MAX_BANK_IDX_WIDTH+MAX_BANK_SET_IDX_WIDTH-1:0] idx;
    logic [BANK_L0_IDX_WIDTH+BANK_L0_SET_IDX_WIDTH-1:0] idx_l0;
    logic [BANK_L1_IDX_WIDTH+BANK_L1_SET_IDX_WIDTH-1:0] idx_l1;
    logic [BANK_L2_IDX_WIDTH+BANK_L2_SET_IDX_WIDTH-1:0] idx_l2;
    logic [BANK_L3_IDX_WIDTH+BANK_L3_SET_IDX_WIDTH-1:0] idx_l3;
    logic [BANK_L4_IDX_WIDTH+BANK_L4_SET_IDX_WIDTH-1:0] idx_l4;

    BANK_UPD_ACK_TYPE                                   cur_bank2upd_ack;

    logic                                               upd2bank_req_valid;
    logic                                               upd2bank_req_ready;
    BANK_UPD_REQ_TYPE                                   upd2bank_req;

    logic [2:0]                                         upd_in_lvl;
    logic                                               upd_in_leaf;

//=== MainCode
//=== FSM Stage 1
    always@(posedge clk or negedge rstn) begin
        if(~rstn)
            cs <= S_IDLE;
        else
            cs <= ns;
    end

//=== FSM Stage 2
    always@(*) begin
        ns = cs;
        case(cs)
        S_IDLE  : begin
            if(~upd_req_valid_i)
                ns = S_IDLE;
            else begin
                if(upd_in_lvl==3'd0)      // l0
                    ns = S_L0;
                else if(upd_in_lvl==3'd1) // l1
                    ns = S_L1;
                else if(upd_in_lvl==3'd2) // l2
                    ns = S_L2;
                else if(upd_in_lvl==3'd3) // l3
                    ns = S_L3;
                else if(upd_in_lvl==3'd4) // l4
                    ns = S_L4;
                else
                    ns = S_IDLE;
            end
        end
        S_L0    : begin
            if(~bank2upd_ack_valid_i[0])
                ns = S_L0;
            else
                ns = S_ACK;
        end
        S_L1    :begin
            if(~bank2upd_ack_valid_i[1])
                ns = S_L1;
            else
                ns = S_ACK;
        end
        S_L2    : begin
            if(~bank2upd_ack_valid_i[2])
                ns = S_L2;
            else
                ns = S_ACK;
        end
        S_L3    : begin
            if(~bank2upd_ack_valid_i[3])
                ns = S_L3;
            else
                ns = S_ACK;
        end
        S_L4    : begin
            if(~bank2upd_ack_valid_i[4])
                ns = S_L4;
            else
                ns = S_ACK;
        end
        S_ACK   : begin
            if(~upd_ack_ready_i)
                ns = S_ACK;
            else
                ns = S_IDLE;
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
                req     <= upd_req_i;
            end
        end
    end

//=== BANK_REQ
//=== BANK_L0_
    always@(posedge clk or negedge rstn) begin
        if(~rstn) begin
            upd2bank_req_valid <= 'd0;
            upd2bank_req       <= 'd0;
        end
        else begin
            if(upd2bank_req_valid) begin
                if(~upd2bank_req_ready)
                    upd2bank_req_valid <= 1'b1;
                else
                    upd2bank_req_valid <= 1'b0;
            end
            else begin
                if(cs!=S_L0 & ns==S_L0) begin
                    upd2bank_req_valid        <= 1'b1;
                    upd2bank_req.req          <= upd_req_i;
                    upd2bank_req.bank_idx     <= {{(MAX_BANK_IDX_WIDTH-BANK_L0_IDX_WIDTH){1'b0}},         idx_l0[BANK_L0_IDX_WIDTH+BANK_L0_SET_IDX_WIDTH-1:BANK_L0_SET_IDX_WIDTH]};
                    upd2bank_req.bank_set_idx <= {{(MAX_BANK_SET_IDX_WIDTH-BANK_L0_SET_IDX_WIDTH){1'b0}}, idx_l0[BANK_L0_SET_IDX_WIDTH-1:0]                                      };
                end
                else if(cs!=S_L1 & ns==S_L1) begin
                    upd2bank_req_valid        <= 1'b1;
                    upd2bank_req.req          <= upd_req_i;
                    upd2bank_req.bank_idx     <= {{(MAX_BANK_IDX_WIDTH-BANK_L1_IDX_WIDTH){1'b0}},         idx_l1[BANK_L1_IDX_WIDTH+BANK_L1_SET_IDX_WIDTH-1:BANK_L1_SET_IDX_WIDTH]};
                    upd2bank_req.bank_set_idx <= {{(MAX_BANK_SET_IDX_WIDTH-BANK_L1_SET_IDX_WIDTH){1'b0}}, idx_l1[BANK_L1_SET_IDX_WIDTH-1:0]                                      };
                end
                else if(cs!=S_L2 & ns==S_L2) begin
                    upd2bank_req_valid        <= 1'b1;
                    upd2bank_req.req          <= upd_req_i;
                    upd2bank_req.bank_idx     <= {{(MAX_BANK_IDX_WIDTH-BANK_L2_IDX_WIDTH){1'b0}},         idx_l2[BANK_L2_IDX_WIDTH+BANK_L2_SET_IDX_WIDTH-1:BANK_L2_SET_IDX_WIDTH]};
                    upd2bank_req.bank_set_idx <= {{(MAX_BANK_SET_IDX_WIDTH-BANK_L2_SET_IDX_WIDTH){1'b0}}, idx_l2[BANK_L2_SET_IDX_WIDTH-1:0]                                      };
                end
                else if(cs!=S_L3 & ns==S_L3) begin
                    upd2bank_req_valid        <= 1'b1;
                    upd2bank_req.req          <= upd_req_i;
                    upd2bank_req.bank_idx     <= {{(MAX_BANK_IDX_WIDTH-BANK_L3_IDX_WIDTH){1'b0}},         idx_l3[BANK_L3_IDX_WIDTH+BANK_L3_SET_IDX_WIDTH-1:BANK_L3_SET_IDX_WIDTH]};
                    upd2bank_req.bank_set_idx <= {{(MAX_BANK_SET_IDX_WIDTH-BANK_L3_SET_IDX_WIDTH){1'b0}}, idx_l3[BANK_L3_SET_IDX_WIDTH-1:0]                                      };
                end
                else if(cs!=S_L4 & ns==S_L4) begin
                    upd2bank_req_valid        <= 1'b1;
                    upd2bank_req.req          <= upd_req_i;
                    upd2bank_req.bank_idx     <= {{(MAX_BANK_IDX_WIDTH-BANK_L4_IDX_WIDTH){1'b0}},         idx_l4[BANK_L4_IDX_WIDTH+BANK_L4_SET_IDX_WIDTH-1:BANK_L4_SET_IDX_WIDTH]};
                    upd2bank_req.bank_set_idx <= {{(MAX_BANK_SET_IDX_WIDTH-BANK_L4_SET_IDX_WIDTH){1'b0}}, idx_l4[BANK_L4_SET_IDX_WIDTH-1:0]                                      };
                end
            end
        end
    end
    
    assign upd2bank_req_valid_o[0] = (cs==S_L0) & upd2bank_req_valid;
    assign upd2bank_req_valid_o[1] = (cs==S_L1) & upd2bank_req_valid;
    assign upd2bank_req_valid_o[2] = (cs==S_L2) & upd2bank_req_valid;
    assign upd2bank_req_valid_o[3] = (cs==S_L3) & upd2bank_req_valid;
    assign upd2bank_req_valid_o[4] = (cs==S_L4) & upd2bank_req_valid;
    assign upd2bank_req_ready      = (cs==S_L0) ? upd2bank_req_ready_i[0] :
                                     (cs==S_L1) ? upd2bank_req_ready_i[1] :
                                     (cs==S_L2) ? upd2bank_req_ready_i[2] :
                                     (cs==S_L3) ? upd2bank_req_ready_i[3] :
                                     (cs==S_L4) ? upd2bank_req_ready_i[4] :
                                     1'b0;
    assign upd2bank_req_o[0]       = (cs==S_L0) ? upd2bank_req : 'd0;
    assign upd2bank_req_o[1]       = (cs==S_L1) ? upd2bank_req : 'd0;
    assign upd2bank_req_o[2]       = (cs==S_L2) ? upd2bank_req : 'd0;
    assign upd2bank_req_o[3]       = (cs==S_L3) ? upd2bank_req : 'd0;
    assign upd2bank_req_o[4]       = (cs==S_L4) ? upd2bank_req : 'd0;



//=== UPD ACK
    assign cur_bank2upd_ack = (cs==S_L0) ? bank2upd_ack_i[0].ack :
                              (cs==S_L1) ? bank2upd_ack_i[1].ack :
                              (cs==S_L2) ? bank2upd_ack_i[2].ack :
                              (cs==S_L3) ? bank2upd_ack_i[3].ack :
                              (cs==S_L4) ? bank2upd_ack_i[4].ack :
                                           bank2upd_ack_i[0].ack;

generate
    if(CACHE_TYPE==0) begin : s2ptc_upd_ack_o_gen
        always@(posedge clk or negedge rstn) begin
            if(~rstn) begin
                upd_ack_valid_o <= 1'b0;
                upd_ack_o       <= 'd0;
            end
            else begin
                if(upd_ack_valid_o) begin
                    if(~upd_ack_ready_i)
                        upd_ack_valid_o <= 1'b1;
                    else
                        upd_ack_valid_o <= 1'b0;
                end
                else begin
                    if(cs!=S_ACK && ns==S_ACK) begin
                        upd_ack_valid_o             <= 1'b1;
                        upd_ack_o.idx               <= req.idx;
                        upd_ack_o.lvl               <= 'd0;
                        upd_ack_o.prefetched        <= 'd0;
                        upd_ack_o.addr              <= 'd0;
                        upd_ack_o.gscid             <= 'd0;
                        upd_ack_o.N                 <= 'd0;
                        upd_ack_o.PBMT              <= 'd0;
                        upd_ack_o.D                 <= 'd0;
                        upd_ack_o.A                 <= 'd0;
                        upd_ack_o.PPN               <= 'd0;
                        upd_ack_o.PERM              <= 'd0;
                        upd_ack_o.V                 <= 'd0;
                    end
                end
            end
        end
    end
    else begin : s1ptc_upd_ack_o_gen
        always@(posedge clk or negedge rstn) begin
            if(~rstn) begin
                upd_ack_valid_o <= 1'b0;
                upd_ack_o       <= 'd0;
            end
            else begin
                if(upd_ack_valid_o) begin
                    if(~upd_ack_ready_i)
                        upd_ack_valid_o <= 1'b1;
                    else
                        upd_ack_valid_o <= 1'b0;
                end
                else begin
                    if(cs!=S_ACK && ns==S_ACK) begin
                        upd_ack_valid_o             <= 1'b1;
                        upd_ack_o.idx               <= req.idx;
                        upd_ack_o.lvl               <= 'd0;
                        upd_ack_o.prefetched        <= 'd0;
                        upd_ack_o.addr              <= 'd0;
                        upd_ack_o.gv                <= 'd0;
                        upd_ack_o.gscid             <= 'd0;
                        upd_ack_o.pscid             <= 'd0;
                        upd_ack_o.sxl               <= 'd0;
                        upd_ack_o.N                 <= 'd0;
                        upd_ack_o.PBMT              <= 'd0;
                        upd_ack_o.D                 <= 'd0;
                        upd_ack_o.A                 <= 'd0;
                        upd_ack_o.PPN               <= 'd0;
                        upd_ack_o.PERM              <= 'd0;
                        upd_ack_o.V                 <= 'd0;
                    end
                end
            end
        end
    end
endgenerate


//=== IDX inst
    assign upd_in_lvl   = upd_req_i.lvl;
    assign upd_in_leaf  = upd_req_i.PERM[2] | upd_req_i.PERM[0];

generate
    if(CACHE_TYPE==0) begin : s2ptc_idx_gen
        assign idx_gv       = 1'b1;
        assign idx_gscid    = (cs==S_IDLE) ? upd_req_i.gscid    : req.gscid;
        assign idx_pscid    = 'd0;
        assign idx_addr     = (cs==S_IDLE) ? upd_req_i.addr     : req.addr;
        assign idx_lvl      = (cs==S_IDLE) ? upd_req_i.lvl      : req.lvl;
        assign idx_l0 = idx[BANK_L0_IDX_WIDTH+BANK_L0_SET_IDX_WIDTH-1:0];
        assign idx_l1 = idx[BANK_L1_IDX_WIDTH+BANK_L1_SET_IDX_WIDTH-1:0];
        assign idx_l2 = idx[BANK_L2_IDX_WIDTH+BANK_L2_SET_IDX_WIDTH-1:0];
        assign idx_l3 = idx[BANK_L3_IDX_WIDTH+BANK_L3_SET_IDX_WIDTH-1:0];
        assign idx_l4 = idx[BANK_L4_IDX_WIDTH+BANK_L4_SET_IDX_WIDTH-1:0];
    end
    else begin : s1ptc_idx_gen
        assign idx_gv       = (cs==S_IDLE) ? upd_req_i.gv       : req.gv;
        assign idx_gscid    = (cs==S_IDLE) ? upd_req_i.gscid    : req.gscid;
        assign idx_pscid    = (cs==S_IDLE) ? upd_req_i.pscid    : req.pscid;
        assign idx_addr     = (cs==S_IDLE) ? upd_req_i.addr     : req.addr;
        assign idx_lvl      = (cs==S_IDLE) ? upd_req_i.lvl      : req.lvl;
        assign idx_l0 = idx[BANK_L0_IDX_WIDTH+BANK_L0_SET_IDX_WIDTH-1:0];
        assign idx_l1 = idx[BANK_L1_IDX_WIDTH+BANK_L1_SET_IDX_WIDTH-1:0];
        assign idx_l2 = idx[BANK_L2_IDX_WIDTH+BANK_L2_SET_IDX_WIDTH-1:0];
        assign idx_l3 = idx[BANK_L3_IDX_WIDTH+BANK_L3_SET_IDX_WIDTH-1:0];
        assign idx_l4 = idx[BANK_L4_IDX_WIDTH+BANK_L4_SET_IDX_WIDTH-1:0];
    end
endgenerate

    iommu_atd_ptc_mtlb_idx #(
    .CACHE_TYPE     (CACHE_TYPE                                 ), // 0:S2PTC, 1:S1PTC
    .IDX_WIDTH      (MAX_BANK_IDX_WIDTH+MAX_BANK_SET_IDX_WIDTH  )  // = 7
    ) U_idx_gen(
    .gv             (idx_gv                     ),
    .gscid          (idx_gscid                  ),
    .pscid          (idx_pscid                  ),
    .addr           (idx_addr                   ),
    .lvl            (idx_lvl                    ),
    .idx            (idx                        )
    );




endmodule
