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
module iommu_acd_mtlb_lkp_cabin #(
    parameter type          LOOKUP_REQ_TYPE             = iommu_acd_pkg::lookup_req_t,
    parameter type          LOOKUP_ACK_TYPE             = iommu_acd_pkg::lookup_ack_t,
    parameter type          UPDATE_REQ_TYPE             = iommu_acd_pkg::update_req_t,
    parameter type          BANK_LKP_REQ_TYPE           = iommu_acd_pkg::bank_lkp_req_t,
    parameter type          BANK_LKP_ACK_TYPE           = iommu_acd_pkg::bank_lkp_ack_t,
    parameter   CABIN_IDX_WIDTH             = 2,
    parameter   BANK_4K_IDX_WIDTH           = 3,
    parameter   BANK_2M_IDX_WIDTH           = 2,
    parameter   BANK_1G_IDX_WIDTH           = 2,
    parameter   BANK_0T_IDX_WIDTH           = 2,
    parameter   BANK_4K_SET_IDX_WIDTH       = 3,
    parameter   BANK_2M_SET_IDX_WIDTH       = 2,
    parameter   BANK_1G_SET_IDX_WIDTH       = 1,
    parameter   BANK_0T_SET_IDX_WIDTH       = 1,
    parameter   BANK_4K_NUM                 = 2**BANK_4K_IDX_WIDTH,
    parameter   BANK_2M_NUM                 = 2**BANK_2M_IDX_WIDTH,
    parameter   BANK_1G_NUM                 = 2**BANK_1G_IDX_WIDTH,
    parameter   BANK_0T_NUM                 = 2**BANK_0T_IDX_WIDTH,
    parameter   BANK_4K_SET_NUM             = 2**BANK_4K_SET_IDX_WIDTH,
    parameter   BANK_2M_SET_NUM             = 2**BANK_2M_SET_IDX_WIDTH,
    parameter   BANK_1G_SET_NUM             = 2**BANK_1G_SET_IDX_WIDTH,
    parameter   BANK_0T_SET_NUM             = 2**BANK_0T_SET_IDX_WIDTH,
    parameter   SPARE_PARAM                 = 0
)(

    input  logic                                        clk,
    input  logic                                        rstn,
    // IDX
    input  logic [CABIN_IDX_WIDTH-1:0]                  cabin_idx,
    // LKP INPUT
    input  logic                                        lkp_req_valid_i,
    input  LOOKUP_REQ_TYPE                              lkp_req_i,
    // LKP OUTPUT
    output logic                                        lkp_ack_valid_o,
    input  logic                                        lkp_ack_ready_i,
    output UPDATE_REQ_TYPE                              lkp_ack_o,
    output logic                                        lkp_ack_hit_o,
    // BANK REQ                                         
    output logic [3:0]                                  lkp2bank_req_valid_o,   // [0]: BANK_4K, [1]: BANK_2M, [2]:BANK_1G, [3]:BANK_512G
    input  logic [3:0]                                  lkp2bank_req_ready_i,
    output BANK_LKP_REQ_TYPE [3:0]                      lkp2bank_req_o,
    // BANK ACK                                         
    input  logic [3:0]                                  bank2lkp_ack_valid_i,
    input  BANK_LKP_ACK_TYPE [3:0]                      bank2lkp_ack_i,
    // VALID OUT
    output logic                                        valid_o,
    // BANK STATUS INPUT
    input  logic [3:0]                                  bank_valid_i,
    input  logic                                        spare_in

);
//=== Declare
    localparam MAX_BANK_IDX_WIDTH_0 = (BANK_4K_IDX_WIDTH > BANK_2M_IDX_WIDTH) ? BANK_4K_IDX_WIDTH : BANK_2M_IDX_WIDTH;
    localparam MAX_BANK_IDX_WIDTH_1 = (BANK_1G_IDX_WIDTH > BANK_0T_IDX_WIDTH) ? BANK_1G_IDX_WIDTH : BANK_0T_IDX_WIDTH;
    localparam MAX_BANK_IDX_WIDTH   = (MAX_BANK_IDX_WIDTH_0 > MAX_BANK_IDX_WIDTH_1) ? MAX_BANK_IDX_WIDTH_0 : MAX_BANK_IDX_WIDTH_1;

    localparam MAX_BANK_SET_IDX_WIDTH_0 = (BANK_4K_SET_IDX_WIDTH > BANK_2M_SET_IDX_WIDTH) ? BANK_4K_SET_IDX_WIDTH : BANK_2M_SET_IDX_WIDTH;
    localparam MAX_BANK_SET_IDX_WIDTH_1 = (BANK_1G_SET_IDX_WIDTH > BANK_0T_SET_IDX_WIDTH) ? BANK_1G_SET_IDX_WIDTH : BANK_0T_SET_IDX_WIDTH;
    localparam MAX_BANK_SET_IDX_WIDTH   = (MAX_BANK_SET_IDX_WIDTH_0 > MAX_BANK_SET_IDX_WIDTH_1) ? MAX_BANK_SET_IDX_WIDTH_0 : MAX_BANK_SET_IDX_WIDTH_1;

    localparam S_IDLE = 4'b000;
    localparam S_ACK  = 4'b110;
    localparam S_ALL  = 4'b111;
    localparam S_WAIT_ALL_ACK = 4'b101;

    logic [3:0]                                         cs, ns;
    LOOKUP_REQ_TYPE                                     req;

    logic [23:0]                                        idx_device_id;
    logic                                               idx_process_id_valid;
    logic [19:0]                                        idx_process_id;
    logic [63:12]                                       idx_va;
    logic [1:0]                                         idx_page_size[3:0];
    logic [MAX_BANK_IDX_WIDTH+MAX_BANK_SET_IDX_WIDTH-1:0] idx[3:0];
    logic [BANK_4K_IDX_WIDTH+BANK_4K_SET_IDX_WIDTH-1:0] idx_4k;
    logic [BANK_2M_IDX_WIDTH+BANK_2M_SET_IDX_WIDTH-1:0] idx_2m;
    logic [BANK_1G_IDX_WIDTH+BANK_1G_SET_IDX_WIDTH-1:0] idx_1g;
    logic [BANK_0T_IDX_WIDTH+BANK_0T_SET_IDX_WIDTH-1:0] idx_0t;

    BANK_LKP_ACK_TYPE                                   cur_bank2lkp_ack[3:0];
    BANK_LKP_ACK_TYPE                                   fast_bank2lkp_ack;

    logic                                               lkp2bank_req_valid[3:0];   // [0]: BANK_4K, [1]: BANK_2M, [2]:BANK_1G, [3]:BANK_512G
    logic                                               lkp2bank_req_ready[3:0];
    BANK_LKP_REQ_TYPE                                   lkp2bank_req[3:0];

    logic [3:0]                                         lkp_all_ack_got, lkp_fast_ack_got;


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
            if(~lkp_req_valid_i)
                ns = S_IDLE;
            else begin
                ns = S_ALL;
            end
        end
        S_ACK   : begin
            if(~lkp_ack_ready_i)
                ns = S_ACK;
            else begin
                if(&lkp_all_ack_got)
                    ns = S_IDLE;
                else
                    ns = S_WAIT_ALL_ACK;
            end
        end
        S_WAIT_ALL_ACK: begin
            if(&lkp_all_ack_got)
                ns = S_IDLE;
            else
                ns = S_WAIT_ALL_ACK;
        end
        S_ALL   : begin
            if(|lkp_fast_ack_got)
                ns = S_ACK;
            else if(&lkp_all_ack_got)
                ns = S_ACK;
            else
                ns = S_ALL;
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
            if(cs!=S_IDLE & ns==S_IDLE) begin
                valid_o <= 1'b0;
                req     <= req;
            end
            else if(cs==S_IDLE & ns!=S_IDLE) begin
                valid_o <= 1'b1;
                req     <= lkp_req_i;
            end
        end
    end

//=== BANK_REQ
//=== BANK_4K_
genvar i;
generate
    for(i=0; i<4; i++) begin : lkp2bank_req_gen
        always@(posedge clk or negedge rstn) begin
            if(~rstn) begin
                lkp2bank_req_valid  [i] <= 'd0;
                lkp2bank_req        [i] <= 'd0;
            end
            else begin
                if(lkp2bank_req_valid[i]) begin
                    if(~lkp2bank_req_ready[i])
                        lkp2bank_req_valid[i] <= 1'b1;
                    else
                        lkp2bank_req_valid[i] <= 1'b0;
                end
                else begin
                    if(cs==S_IDLE & ns==S_ALL) begin
                        lkp2bank_req_valid[i]       <= 1'b1;
                        lkp2bank_req[i].req         <= lkp_req_i;
                        lkp2bank_req[i].bank_idx    <= i==0 ? {{(MAX_BANK_IDX_WIDTH-BANK_4K_IDX_WIDTH){1'b0}},         idx_4k[BANK_4K_IDX_WIDTH+BANK_4K_SET_IDX_WIDTH-1:BANK_4K_SET_IDX_WIDTH]} :
                                                       i==1 ? {{(MAX_BANK_IDX_WIDTH-BANK_2M_IDX_WIDTH){1'b0}},         idx_2m[BANK_2M_IDX_WIDTH+BANK_2M_SET_IDX_WIDTH-1:BANK_2M_SET_IDX_WIDTH]} :
                                                       i==2 ? {{(MAX_BANK_IDX_WIDTH-BANK_1G_IDX_WIDTH){1'b0}},         idx_1g[BANK_1G_IDX_WIDTH+BANK_1G_SET_IDX_WIDTH-1:BANK_1G_SET_IDX_WIDTH]} :
                                                       i==3 ? {{(MAX_BANK_IDX_WIDTH-BANK_0T_IDX_WIDTH){1'b0}},         idx_0t[BANK_0T_IDX_WIDTH+BANK_0T_SET_IDX_WIDTH-1:BANK_0T_SET_IDX_WIDTH]} :
                                                              {{(MAX_BANK_IDX_WIDTH-BANK_4K_IDX_WIDTH){1'b0}},         idx_4k[BANK_4K_IDX_WIDTH+BANK_4K_SET_IDX_WIDTH-1:BANK_4K_SET_IDX_WIDTH]} ;
                        lkp2bank_req[i].bank_set_idx<= i==0 ? {{(MAX_BANK_SET_IDX_WIDTH-BANK_4K_SET_IDX_WIDTH){1'b0}}, idx_4k[BANK_4K_SET_IDX_WIDTH-1:0]                                      } :
                                                       i==1 ? {{(MAX_BANK_SET_IDX_WIDTH-BANK_2M_SET_IDX_WIDTH){1'b0}}, idx_2m[BANK_2M_SET_IDX_WIDTH-1:0]                                      } :
                                                       i==2 ? {{(MAX_BANK_SET_IDX_WIDTH-BANK_1G_SET_IDX_WIDTH){1'b0}}, idx_1g[BANK_1G_SET_IDX_WIDTH-1:0]                                      } :
                                                       i==3 ? {{(MAX_BANK_SET_IDX_WIDTH-BANK_0T_SET_IDX_WIDTH){1'b0}}, idx_0t[BANK_0T_SET_IDX_WIDTH-1:0]                                      } :
                                                              {{(MAX_BANK_SET_IDX_WIDTH-BANK_4K_SET_IDX_WIDTH){1'b0}}, idx_4k[BANK_4K_SET_IDX_WIDTH-1:0]                                      } ;
                    end
                end
            end
        end
    end
endgenerate

    assign lkp2bank_req_valid_o[0] = lkp2bank_req_valid[0];
    assign lkp2bank_req_valid_o[1] = lkp2bank_req_valid[1];
    assign lkp2bank_req_valid_o[2] = lkp2bank_req_valid[2];
    assign lkp2bank_req_valid_o[3] = lkp2bank_req_valid[3];
    assign lkp2bank_req_ready[0]   = lkp2bank_req_ready_i[0] ;
    assign lkp2bank_req_ready[1]   = lkp2bank_req_ready_i[1] ;
    assign lkp2bank_req_ready[2]   = lkp2bank_req_ready_i[2] ;
    assign lkp2bank_req_ready[3]   = lkp2bank_req_ready_i[3] ;
    assign lkp2bank_req_o[0]       = lkp2bank_req[0];
    assign lkp2bank_req_o[1]       = lkp2bank_req[1];
    assign lkp2bank_req_o[2]       = lkp2bank_req[2];
    assign lkp2bank_req_o[3]       = lkp2bank_req[3];


//=== LKP ACK
genvar j;
generate
    for(j=0; j<4; j++) begin : lkp_ack_got_gen
        always@(posedge clk or negedge rstn) begin
            if(~rstn) begin
                lkp_all_ack_got[j]  <= 1'b0;
                cur_bank2lkp_ack[j] <= 'd0;
            end
            else begin
                if(ns==S_IDLE) begin
                    lkp_all_ack_got[j]  <= 1'b0;
                    cur_bank2lkp_ack[j] <= 'd0;
                end
                else if(bank2lkp_ack_valid_i[j]) begin
                    lkp_all_ack_got[j]  <= 1'b1;
                    cur_bank2lkp_ack[j] <= bank2lkp_ack_i[j];
                end
            end
        end
    end
endgenerate

always@(*) begin
    lkp_fast_ack_got = 4'd0;
    fast_bank2lkp_ack= 'd0;
    if(lkp_all_ack_got[0] &  cur_bank2lkp_ack[0].hit) begin // got hit 4K translation, no wait for other bank
        lkp_fast_ack_got = 4'b0001;
        fast_bank2lkp_ack= cur_bank2lkp_ack[0];
    end
    else if(lkp_all_ack_got[1] &  cur_bank2lkp_ack[1].hit &
            lkp_all_ack_got[0] & ~cur_bank2lkp_ack[0].hit) begin// got hit 2M translation and 4K miss
        lkp_fast_ack_got = 4'b0010;
        fast_bank2lkp_ack= cur_bank2lkp_ack[1];
    end
    else if(lkp_all_ack_got[2] &  cur_bank2lkp_ack[2].hit &
            lkp_all_ack_got[1] & ~cur_bank2lkp_ack[1].hit &
            lkp_all_ack_got[0] & ~cur_bank2lkp_ack[0].hit) begin// got hit 1G translation and 4K/2M miss
        lkp_fast_ack_got = 4'b0100;
        fast_bank2lkp_ack= cur_bank2lkp_ack[2];
    end
    else if(lkp_all_ack_got[3] &  cur_bank2lkp_ack[3].hit &
            lkp_all_ack_got[2] & ~cur_bank2lkp_ack[2].hit &
            lkp_all_ack_got[1] & ~cur_bank2lkp_ack[1].hit &
            lkp_all_ack_got[0] & ~cur_bank2lkp_ack[0].hit) begin
        lkp_fast_ack_got = 4'b1000;
        fast_bank2lkp_ack= cur_bank2lkp_ack[3];
    end
    else begin
        lkp_fast_ack_got = 4'b0000;
        fast_bank2lkp_ack= 'd0;
    end
end

    always@(posedge clk or negedge rstn) begin
        if(~rstn) begin
            lkp_ack_valid_o <= 1'b0;
            lkp_ack_o       <= 'd0;
            lkp_ack_hit_o   <= 1'b0;
        end
        else begin
            if(lkp_ack_valid_o) begin
                if(~lkp_ack_ready_i)
                    lkp_ack_valid_o <= 1'b1;
                else
                    lkp_ack_valid_o <= 1'b0;
            end
            else begin
                if(cs!=S_ACK && ns==S_ACK) begin
                    lkp_ack_valid_o             <= 1'b1;
                    if(|lkp_fast_ack_got) begin
                        lkp_ack_hit_o           <= 1'b1;
                    end
                    else begin
                        lkp_ack_hit_o           <= 1'b0;
                    end
                    lkp_ack_o.idx               <= req.idx                          ;
                    lkp_ack_o.is_translated     <= req.is_translated                ;
                    lkp_ack_o.process_id_valid  <= req.process_id_valid             ;
                    if(|lkp_fast_ack_got) begin
                        lkp_ack_o.PBMT              <= fast_bank2lkp_ack.ack.PBMT   ;
                        lkp_ack_o.GPPN              <= fast_bank2lkp_ack.ack.GPPN   ;
                        lkp_ack_o.ENATS             <= fast_bank2lkp_ack.ack.ENATS  ;
                        lkp_ack_o.T2GPA             <= fast_bank2lkp_ack.ack.T2GPA  ;
                        lkp_ack_o.DTF               <= fast_bank2lkp_ack.ack.DTF    ;
                        lkp_ack_o.PDTV              <= fast_bank2lkp_ack.ack.PDTV   ;
                        lkp_ack_o.DPE               <= fast_bank2lkp_ack.ack.DPE    ;
                        lkp_ack_o.SXL               <= fast_bank2lkp_ack.ack.SXL    ;
                        lkp_ack_o.ENS               <= fast_bank2lkp_ack.ack.ENS    ;
                        lkp_ack_o.SUM               <= fast_bank2lkp_ack.ack.SUM    ;
                        lkp_ack_o.S1_D              <= fast_bank2lkp_ack.ack.S1_D   ;
                        lkp_ack_o.S2_D              <= fast_bank2lkp_ack.ack.S2_D   ;
                        lkp_ack_o.SADE              <= fast_bank2lkp_ack.ack.SADE   ;
                        lkp_ack_o.GADE              <= fast_bank2lkp_ack.ack.GADE   ;
                        lkp_ack_o.N                 <= fast_bank2lkp_ack.ack.N      ;
                        lkp_ack_o.S1_PERM           <= fast_bank2lkp_ack.ack.S1_PERM;
                        lkp_ack_o.S2_PERM           <= fast_bank2lkp_ack.ack.S2_PERM;
                        lkp_ack_o.S1SIZE            <= fast_bank2lkp_ack.ack.S1SIZE ;
                        lkp_ack_o.S2SIZE            <= fast_bank2lkp_ack.ack.S2SIZE ;
                        lkp_ack_o.S1MODE            <= fast_bank2lkp_ack.ack.S1MODE ;
                        lkp_ack_o.S2MODE            <= fast_bank2lkp_ack.ack.S2MODE ;
                        lkp_ack_o.PDTMODE           <= fast_bank2lkp_ack.ack.PDTMODE;
                        lkp_ack_o.PSCID             <= fast_bank2lkp_ack.ack.PSCID  ;
                        lkp_ack_o.GSCID             <= fast_bank2lkp_ack.ack.GSCID  ;
                        lkp_ack_o.PPN               <= fast_bank2lkp_ack.ack.PPN    ;
                    end
                    else begin
                        lkp_ack_o.PBMT              <= 'd0;
                        lkp_ack_o.GPPN              <= 'd0;
                        lkp_ack_o.ENATS             <= 'd0;
                        lkp_ack_o.T2GPA             <= 'd0;
                        lkp_ack_o.DTF               <= 'd0;
                        lkp_ack_o.PDTV              <= 'd0;
                        lkp_ack_o.DPE               <= 'd0;
                        lkp_ack_o.SXL               <= 'd0;
                        lkp_ack_o.ENS               <= 'd0;
                        lkp_ack_o.SUM               <= 'd0;
                        lkp_ack_o.S1_D              <= 'd0;
                        lkp_ack_o.S2_D              <= 'd0;
                        lkp_ack_o.SADE              <= 'd0;
                        lkp_ack_o.GADE              <= 'd0;
                        lkp_ack_o.N                 <= 'd0;
                        lkp_ack_o.S1_PERM           <= 'd0;
                        lkp_ack_o.S2_PERM           <= 'd0;
                        lkp_ack_o.S1SIZE            <= 'd0;
                        lkp_ack_o.S2SIZE            <= 'd0;
                        lkp_ack_o.S1MODE            <= 'd0;
                        lkp_ack_o.S2MODE            <= 'd0;
                        lkp_ack_o.PDTMODE           <= 'd0;
                        lkp_ack_o.PSCID             <= 'd0;
                        lkp_ack_o.GSCID             <= 'd0;
                        lkp_ack_o.PPN               <= 'd0;
                    end
                    lkp_ack_o.process_id        <= req.process_id                   ;
                    lkp_ack_o.device_id         <= req.device_id                    ;
                    lkp_ack_o.va                <= req.va                           ;
                end
            end
        end
    end


//=== IDX inst
    assign idx_device_id        = (cs==S_IDLE) ? lkp_req_i.device_id        : req.device_id;
    assign idx_process_id_valid = (cs==S_IDLE) ? lkp_req_i.process_id_valid : req.process_id_valid;
    assign idx_process_id       = (cs==S_IDLE) ? lkp_req_i.process_id       : req.process_id;
    assign idx_va               = (cs==S_IDLE) ? lkp_req_i.va               : req.va;                
    assign idx_4k = idx[0][BANK_4K_IDX_WIDTH+BANK_4K_SET_IDX_WIDTH-1:0];
    assign idx_2m = idx[1][BANK_2M_IDX_WIDTH+BANK_2M_SET_IDX_WIDTH-1:0];
    assign idx_1g = idx[2][BANK_1G_IDX_WIDTH+BANK_1G_SET_IDX_WIDTH-1:0];
    assign idx_0t = idx[3][BANK_0T_IDX_WIDTH+BANK_0T_SET_IDX_WIDTH-1:0];

genvar k;
generate
    for(k=0; k<4; k++) begin : idx_gen
        assign idx_page_size[k] = 2'(k);
        iommu_acd_mtlb_idx #(
        .IDX_WIDTH      (MAX_BANK_IDX_WIDTH+MAX_BANK_SET_IDX_WIDTH  ) // = 7
        ) U_idx_gen(
        .device_id          (idx_device_id          ),
        .process_id_valid   (idx_process_id_valid   ),
        .process_id         (idx_process_id         ),
        .va                 (idx_va                 ),
        .page_size          (idx_page_size[k]       ),
        .idx                (idx[k]                 ) 
        );
    end
endgenerate


endmodule
