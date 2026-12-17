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

module iommu_atd_ptc_mtlb_inv_cabin_wrap #(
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
    parameter   CABIN_NUM                   = 2**CABIN_IDX_WIDTH,
    parameter   BANK_L0_NUM                 = 2**BANK_L0_IDX_WIDTH,
    parameter   BANK_L1_NUM                 = 2**BANK_L1_IDX_WIDTH,
    parameter   BANK_L2_NUM                 = 2**BANK_L2_IDX_WIDTH,
    parameter   BANK_L0_SET_NUM             = 2**BANK_L0_SET_IDX_WIDTH,
    parameter   BANK_L1_SET_NUM             = 2**BANK_L1_SET_IDX_WIDTH,
    parameter   BANK_L2_SET_NUM             = 2**BANK_L2_SET_IDX_WIDTH,
    parameter   SPARE_PARAM                 = 0
)(                                                      
// IO
    input  logic                                        clk,
    input  logic                                        rstn,
    // INV INPUT                                        
    input  logic                                        invalid_req_valid_i,
    output logic                                        invalid_req_ready_o,
    input  INVALID_REQ_TYPE                             invalid_req_i,
    // INV ACK OUTPUT                                       
    output logic                                        invalid_ack_valid_o,
    input  logic                                        invalid_ack_ready_i,
    output INVALID_REQ_TYPE                             invalid_ack_o,
    // BANK REQ                                         
    output logic             [4:0] [CABIN_NUM-1:0]      inv2bank_req_valid_o,   // [0]: BANK_L0, [1]: BANK_L1, [2]:BANK_L2
    input  logic             [4:0] [CABIN_NUM-1:0]      inv2bank_req_ready_i,
    output BANK_INV_REQ_TYPE [4:0] [CABIN_NUM-1:0]      inv2bank_req_o,
    // BANK ACK                                         
    input  logic             [4:0] [CABIN_NUM-1:0]      bank2inv_ack_valid_i,
    input  BANK_INV_ACK_TYPE [4:0] [CABIN_NUM-1:0]      bank2inv_ack_i,
    // INV REQ TO microTLB
    output logic                                        invalid_req_valid_o,
    input  logic                                        invalid_req_ready_i,
    output INVALID_REQ_TYPE                             invalid_req_o,
    //
    input  logic                                        spare_in
);
//=== Declare
    typedef struct packed {
        logic [4:0]                                     valid;
        logic [4:0]                                     ready;
        BANK_INV_REQ_TYPE [4:0]                         req;
    } cabin_bank_inv_req_t;

    typedef struct packed {
        logic [4:0]                                     valid;
        BANK_INV_ACK_TYPE [4:0]                         ack;
    } cabin_bank_inv_ack_t;

    logic                [CABIN_NUM-1:0]                cabin_inv_req_valid_i;
    INVALID_REQ_TYPE     [CABIN_NUM-1:0]                cabin_inv_req_i      ;
    logic                [CABIN_NUM-1:0]                cabin_inv_ack_valid_o;
    logic                [CABIN_NUM-1:0]                cabin_inv_ack_ready_i;
    INVALID_REQ_TYPE     [CABIN_NUM-1:0]                cabin_inv_ack_o      ;
    cabin_bank_inv_req_t [CABIN_NUM-1:0]                cabin_inv2bank_req;
    cabin_bank_inv_ack_t [CABIN_NUM-1:0]                cabin_bank2inv_ack;
    logic                [CABIN_NUM-1:0]                cabin_valid_o;
    logic                [CABIN_NUM-1:0]                cabin_inv_req_valid_o;
    logic                [CABIN_NUM-1:0]                cabin_inv_req_ready_i;
    INVALID_REQ_TYPE     [CABIN_NUM-1:0]                cabin_inv_req_o;


//=== Main Code
    assign invalid_req_ready_o = ~(&cabin_valid_o);      // ready low if all cabin occupied

//=== inv2bank req dmux
genvar k;
generate
    for(k=0; k<CABIN_NUM; k++) begin : inv2bank_req_connect_gen
        // CABIN_k_ to BANK_l0_
        assign inv2bank_req_valid_o[0][k]       = cabin_inv2bank_req[k].valid[0];
        assign cabin_inv2bank_req[k].ready[0]   = inv2bank_req_ready_i[0][k];
        assign inv2bank_req_o[0][k]             = cabin_inv2bank_req[k].valid[0] ? cabin_inv2bank_req[k].req[0] : 'd0;
        // CABIN_k_ to BANK_l1_
        assign inv2bank_req_valid_o[1][k]       = cabin_inv2bank_req[k].valid[1];
        assign cabin_inv2bank_req[k].ready[1]   = inv2bank_req_ready_i[1][k];
        assign inv2bank_req_o[1][k]             = cabin_inv2bank_req[k].valid[1] ? cabin_inv2bank_req[k].req[1] : 'd0;
        // CABIN_k_ to BANK_l2_
        assign inv2bank_req_valid_o[2][k]       = cabin_inv2bank_req[k].valid[2];
        assign cabin_inv2bank_req[k].ready[2]   = inv2bank_req_ready_i[2][k];
        assign inv2bank_req_o[2][k]             = cabin_inv2bank_req[k].valid[2] ? cabin_inv2bank_req[k].req[2] : 'd0;
        // CABIN_k_ to BANK_l3_
        assign inv2bank_req_valid_o[3][k]       = cabin_inv2bank_req[k].valid[3];
        assign cabin_inv2bank_req[k].ready[3]   = inv2bank_req_ready_i[3][k];
        assign inv2bank_req_o[3][k]             = cabin_inv2bank_req[k].valid[3] ? cabin_inv2bank_req[k].req[3] : 'd0;
        // CABIN_k_ to BANK_l4_
        assign inv2bank_req_valid_o[4][k]       = cabin_inv2bank_req[k].valid[4];
        assign cabin_inv2bank_req[k].ready[4]   = inv2bank_req_ready_i[4][k];
        assign inv2bank_req_o[4][k]             = cabin_inv2bank_req[k].valid[4] ? cabin_inv2bank_req[k].req[4] : 'd0;
    end
endgenerate

//=== bank ack dmux
genvar kk;
generate
    for(kk=0; kk<CABIN_NUM; kk++) begin : bank2inv_ack_connect_gen
        // BANK_0_ to CABIN_kk_
        assign cabin_bank2inv_ack[kk].valid[0]     = bank2inv_ack_valid_i[0][kk];
        assign cabin_bank2inv_ack[kk].ack[0]       = bank2inv_ack_i[0][kk];
        // BANK_1_ to CABIN_kk_
        assign cabin_bank2inv_ack[kk].valid[1]     = bank2inv_ack_valid_i[1][kk];
        assign cabin_bank2inv_ack[kk].ack[1]       = bank2inv_ack_i[1][kk];
        // BANK_2_ to CABIN_kk_
        assign cabin_bank2inv_ack[kk].valid[2]     = bank2inv_ack_valid_i[2][kk];
        assign cabin_bank2inv_ack[kk].ack[2]       = bank2inv_ack_i[2][kk];
        // BANK_3_ to CABIN_kk_
        assign cabin_bank2inv_ack[kk].valid[3]     = bank2inv_ack_valid_i[3][kk];
        assign cabin_bank2inv_ack[kk].ack[3]       = bank2inv_ack_i[3][kk];
        // BANK_4_ to CABIN_kk_
        assign cabin_bank2inv_ack[kk].valid[4]     = bank2inv_ack_valid_i[4][kk];
        assign cabin_bank2inv_ack[kk].ack[4]       = bank2inv_ack_i[4][kk];
    end
endgenerate

//=== invalid ack arbiter
    acd_trans_arb #(
    .ARB_TYPE            (0                      ),   //= 0,
    .REQ_NUM             (CABIN_NUM              ),   //= 2,
    .DATA_TYPE           (INVALID_REQ_TYPE       ),   //= logic,
    .AXIVLDRDY           (1                      )    //= 1
    ) U_translate_ack_arb(
    .clk                    (clk                        ),
    .rstn                   (rstn                       ),
    .req_i                  (cabin_inv_ack_valid_o      ),
    .req_prior_i            ({CABIN_NUM{1'b0}}          ),
    .data_i                 (cabin_inv_ack_o            ),
    .gnt_o                  (cabin_inv_ack_ready_i      ),
    .req_o                  (invalid_ack_valid_o        ),
    .data_o                 (invalid_ack_o              ),
    .gnt_i                  (invalid_ack_ready_i        )
    );


//=== invalid req to microTLB arbiter
    acd_trans_arb #(
    .ARB_TYPE            (0                      ),   //= 0,
    .REQ_NUM             (CABIN_NUM              ),   //= 2,
    .DATA_TYPE           (INVALID_REQ_TYPE       ),   //= logic,
    .AXIVLDRDY           (1                      )    //= 1
    ) U_flb_req_arb(
    .clk                    (clk                        ),
    .rstn                   (rstn                       ),
    .req_i                  (cabin_inv_req_valid_o      ),
    .req_prior_i            ({CABIN_NUM{1'b0}}          ),
    .data_i                 (cabin_inv_req_o            ),
    .gnt_o                  (cabin_inv_req_ready_i      ),
    .req_o                  (invalid_req_valid_o        ),
    .data_o                 (invalid_req_o              ),
    .gnt_i                  (invalid_req_ready_i        )
    );



//=== cabin inst
genvar i;
generate
    for(i=0; i<CABIN_NUM; i++) begin : cabin_inst_gen
        assign cabin_inv_req_i[i] = invalid_req_i;
        iommu_atd_ptc_mtlb_inv_cabin #(
        .CACHE_TYPE                 (CACHE_TYPE                 ), // = 0, // 0:DDTC, 1:PDTC
        .INVALID_REQ_TYPE           (INVALID_REQ_TYPE           ), // = iommu_ack_pkg::invalid_req_t  ,
        .BANK_INV_REQ_TYPE          (BANK_INV_REQ_TYPE          ), // = iommu_ack_pkg::bank_inv_req_t,
        .BANK_INV_ACK_TYPE          (BANK_INV_ACK_TYPE          ), // = iommu_ack_pkg::bank_inv_ack_t,
        .CABIN_IDX_WIDTH            (CABIN_IDX_WIDTH            ), // = iommu_atd_cache_pkg::S2PTC_CABIN_INV_IDX_WIDTH,
        .BANK_L0_IDX_WIDTH          (BANK_L0_IDX_WIDTH          ), // = iommu_atd_cache_pkg::S2PTC_BANK_L0_IDX_WIDTH,
        .BANK_L1_IDX_WIDTH          (BANK_L1_IDX_WIDTH          ), // = iommu_atd_cache_pkg::S2PTC_BANK_L1_IDX_WIDTH,
        .BANK_L2_IDX_WIDTH          (BANK_L2_IDX_WIDTH          ), // = iommu_atd_cache_pkg::S2PTC_BANK_L2_IDX_WIDTH,
        .BANK_L3_IDX_WIDTH          (BANK_L3_IDX_WIDTH          ), // = iommu_atd_cache_pkg::S2PTC_BANK_L2_IDX_WIDTH,
        .BANK_L4_IDX_WIDTH          (BANK_L4_IDX_WIDTH          ), // = iommu_atd_cache_pkg::S2PTC_BANK_L2_IDX_WIDTH,
        .BANK_L0_SET_IDX_WIDTH      (BANK_L0_SET_IDX_WIDTH      ), // = iommu_atd_cache_pkg::S2PTC_BANK_L0_SET_IDX_WIDTH,
        .BANK_L1_SET_IDX_WIDTH      (BANK_L1_SET_IDX_WIDTH      ), // = iommu_atd_cache_pkg::S2PTC_BANK_L1_SET_IDX_WIDTH,
        .BANK_L2_SET_IDX_WIDTH      (BANK_L2_SET_IDX_WIDTH      ), // = iommu_atd_cache_pkg::S2PTC_BANK_L2_SET_IDX_WIDTH,
        .BANK_L3_SET_IDX_WIDTH      (BANK_L3_SET_IDX_WIDTH      ), // = iommu_atd_cache_pkg::S2PTC_BANK_L2_SET_IDX_WIDTH,
        .BANK_L4_SET_IDX_WIDTH      (BANK_L4_SET_IDX_WIDTH      ), // = iommu_atd_cache_pkg::S2PTC_BANK_L2_SET_IDX_WIDTH,
        .SPARE_PARAM                (1'b0                       )  // = 0
        ) U_cabin(
        .clk                        (clk                            ),
        .rstn                       (rstn                           ),
        .cabin_idx                  (CABIN_IDX_WIDTH'(i)            ),
        .inv_req_valid_i            (cabin_inv_req_valid_i       [i]),
        .inv_req_i                  (cabin_inv_req_i             [i]),
        .inv_ack_valid_o            (cabin_inv_ack_valid_o       [i]),
        .inv_ack_ready_i            (cabin_inv_ack_ready_i       [i]),
        .inv_ack_o                  (cabin_inv_ack_o             [i]),
        .inv2bank_req_valid_o       (cabin_inv2bank_req[i].valid    ),   // [0]: BANK_L0, [1]: BANK_L1, [2]:BANK_L2
        .inv2bank_req_ready_i       (cabin_inv2bank_req[i].ready    ),
        .inv2bank_req_o             (cabin_inv2bank_req[i].req      ),
        .bank2inv_ack_valid_i       (cabin_bank2inv_ack[i].valid    ),
        .bank2inv_ack_i             (cabin_bank2inv_ack[i].ack      ),
        .valid_o                    (cabin_valid_o               [i]),
        .inv_req_valid_o            (cabin_inv_req_valid_o       [i]),
        .inv_req_ready_i            (cabin_inv_req_ready_i       [i]),
        .inv_req_o                  (cabin_inv_req_o             [i]),
        .spare_in                   (1'b0                           )
        );

        iommu_acd_bus_handler_queue_entry_update #(.IDX_WIDTH(CABIN_IDX_WIDTH)) U_entry_valid_check(
            .valid_i    (cabin_valid_o              ),
            .update_i   (invalid_req_valid_i        ),
            .tag_i      (CABIN_IDX_WIDTH'(i)        ),
            .update_o   (cabin_inv_req_valid_i[i]   )
        );
    end
endgenerate



endmodule
