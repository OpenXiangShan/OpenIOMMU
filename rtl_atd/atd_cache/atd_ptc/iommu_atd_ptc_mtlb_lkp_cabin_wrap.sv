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

module iommu_atd_ptc_mtlb_lkp_cabin_wrap #(
    parameter   CACHE_TYPE                  = 0, // 0:S2PTC, 1:S1PTC
    parameter type          LOOKUP_REQ_TYPE             = iommu_atd_cache_pkg::s2ptc_lookup_req_t,
    parameter type          LOOKUP_ACK_TYPE             = iommu_atd_cache_pkg::s2ptc_lookup_ack_t,
    parameter type          UPDATE_REQ_TYPE             = iommu_atd_cache_pkg::s2ptc_update_req_t,
    parameter type          BANK_LKP_REQ_TYPE           = iommu_atd_cache_pkg::s2ptc_bank_lkp_req_t,
    parameter type          BANK_LKP_ACK_TYPE           = iommu_atd_cache_pkg::s2ptc_bank_lkp_ack_t,
    parameter   CABIN_IDX_WIDTH             = iommu_atd_cache_pkg::S2PTC_CABIN_LKP_IDX_WIDTH,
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
    // LKP INPUT                                        
    input  logic                                        lookup_req_valid_i,
    output logic                                        lookup_req_ready_o,
    input  LOOKUP_REQ_TYPE                              lookup_req_i,
    // LKP OUTPUT                                       
    output logic                                        lookup_ack_valid_o,
    input  logic                                        lookup_ack_ready_i,
    output UPDATE_REQ_TYPE                              lookup_ack_o,
    output logic                                        lookup_ack_hit_o,
    // BANK REQ                                         
    output logic             [4:0] [CABIN_NUM-1:0]      lkp2bank_req_valid_o,   // [0]: BANK_L0, [1]: BANK_L1, [2]:BANK_L2
    input  logic             [4:0] [CABIN_NUM-1:0]      lkp2bank_req_ready_i,
    output BANK_LKP_REQ_TYPE [4:0] [CABIN_NUM-1:0]      lkp2bank_req_o,
    // BANK ACK                                         
    input  logic             [4:0] [CABIN_NUM-1:0]      bank2lkp_ack_valid_i,
    input  BANK_LKP_ACK_TYPE [4:0] [CABIN_NUM-1:0]      bank2lkp_ack_i,
    // BANK STATUS INPUT
    input  logic [4:0]                                  bank_valid_i,
    //
    input  logic                                        csr_fctl_gxl_i,
    //
    input  logic                                        spare_in
);
//=== Declare
    typedef struct packed {
        logic [4:0]                                     valid;
        logic [4:0]                                     ready;
        BANK_LKP_REQ_TYPE [4:0]                         req;
    } cabin_bank_lkp_req_t;

    typedef struct packed {
        logic [4:0]                                     valid;
        BANK_LKP_ACK_TYPE [4:0]                         ack;
    } cabin_bank_lkp_ack_t;

    typedef struct packed {
        UPDATE_REQ_TYPE                                 ack;
        logic                                           hit;
    } lkp_ack_out_t; //UPDATE_REQ_TYPE

    logic                [CABIN_NUM-1:0]                cabin_lkp_req_valid_i;
    LOOKUP_REQ_TYPE      [CABIN_NUM-1:0]                cabin_lkp_req_i      ;
    logic                [CABIN_NUM-1:0]                cabin_lkp_ack_valid_o;
    logic                [CABIN_NUM-1:0]                cabin_lkp_ack_ready_i;
    UPDATE_REQ_TYPE      [CABIN_NUM-1:0]                cabin_lkp_ack_o      ;
    logic                [CABIN_NUM-1:0]                cabin_lkp_ack_hit_o;
    cabin_bank_lkp_req_t [CABIN_NUM-1:0]                cabin_lkp2bank_req;
    cabin_bank_lkp_ack_t [CABIN_NUM-1:0]                cabin_bank2lkp_ack;
    logic                [CABIN_NUM-1:0]                cabin_valid_o;
                                                        
    lkp_ack_out_t        [CABIN_NUM-1:0]                cabin_lkp_ack_out_mux;
    lkp_ack_out_t                                       lkp_ack_out_muxed;
    UPDATE_REQ_TYPE                                     lkp_ack_out_ack;
    logic                                               lkp_ack_out_hit;

//=== Main Code
    assign lookup_req_ready_o = ~(&cabin_valid_o);      // ready low if all cabin occupied

//=== lkp2bank req dmux
genvar k;
generate
    for(k=0; k<CABIN_NUM; k++) begin : lkp2bank_req_connect_gen
        // CABIN_k_ to BANK_l0_
        assign lkp2bank_req_valid_o[0][k]       = cabin_lkp2bank_req[k].valid[0];
        assign cabin_lkp2bank_req[k].ready[0]   = lkp2bank_req_ready_i[0][k];
        assign lkp2bank_req_o[0][k]             = cabin_lkp2bank_req[k].valid[0] ? cabin_lkp2bank_req[k].req[0] : 'd0;
        // CABIN_k_ to BANK_l1_
        assign lkp2bank_req_valid_o[1][k]       = cabin_lkp2bank_req[k].valid[1];
        assign cabin_lkp2bank_req[k].ready[1]   = lkp2bank_req_ready_i[1][k];
        assign lkp2bank_req_o[1][k]             = cabin_lkp2bank_req[k].valid[1] ? cabin_lkp2bank_req[k].req[1] : 'd0;
        // CABIN_k_ to BANK_l2_
        assign lkp2bank_req_valid_o[2][k]       = cabin_lkp2bank_req[k].valid[2];
        assign cabin_lkp2bank_req[k].ready[2]   = lkp2bank_req_ready_i[2][k];
        assign lkp2bank_req_o[2][k]             = cabin_lkp2bank_req[k].valid[2] ? cabin_lkp2bank_req[k].req[2] : 'd0;
        // CABIN_k_ to BANK_l3_
        assign lkp2bank_req_valid_o[3][k]       = cabin_lkp2bank_req[k].valid[3];
        assign cabin_lkp2bank_req[k].ready[3]   = lkp2bank_req_ready_i[3][k];
        assign lkp2bank_req_o[3][k]             = cabin_lkp2bank_req[k].valid[3] ? cabin_lkp2bank_req[k].req[3] : 'd0;
        // CABIN_k_ to BANK_l3_
        assign lkp2bank_req_valid_o[4][k]       = cabin_lkp2bank_req[k].valid[4];
        assign cabin_lkp2bank_req[k].ready[4]   = lkp2bank_req_ready_i[4][k];
        assign lkp2bank_req_o[4][k]             = cabin_lkp2bank_req[k].valid[4] ? cabin_lkp2bank_req[k].req[4] : 'd0;
    end
endgenerate

//=== bank ack dmux
genvar kk;
generate
    for(kk=0; kk<CABIN_NUM; kk++) begin : bank2lkp_ack_connect_gen
        // BANK_0_ to CABIN_kk_
        assign cabin_bank2lkp_ack[kk].valid[0]     = bank2lkp_ack_valid_i[0][kk];
        assign cabin_bank2lkp_ack[kk].ack[0]       = bank2lkp_ack_i[0][kk];
        // BANK_1_ to CABIN_kk_
        assign cabin_bank2lkp_ack[kk].valid[1]     = bank2lkp_ack_valid_i[1][kk];
        assign cabin_bank2lkp_ack[kk].ack[1]       = bank2lkp_ack_i[1][kk];
        // BANK_2_ to CABIN_kk_
        assign cabin_bank2lkp_ack[kk].valid[2]     = bank2lkp_ack_valid_i[2][kk];
        assign cabin_bank2lkp_ack[kk].ack[2]       = bank2lkp_ack_i[2][kk];
        // BANK_3_ to CABIN_kk_
        assign cabin_bank2lkp_ack[kk].valid[3]     = bank2lkp_ack_valid_i[3][kk];
        assign cabin_bank2lkp_ack[kk].ack[3]       = bank2lkp_ack_i[3][kk];
        // BANK_4_ to CABIN_kk_
        assign cabin_bank2lkp_ack[kk].valid[4]     = bank2lkp_ack_valid_i[4][kk];
        assign cabin_bank2lkp_ack[kk].ack[4]       = bank2lkp_ack_i[4][kk];
    end
endgenerate

//=== lookup ack arbiter
genvar lko;
generate
    for(lko=0; lko<CABIN_NUM; lko++) begin : lkp_ack_out_mux_gen
        assign cabin_lkp_ack_out_mux[lko].ack = cabin_lkp_ack_o[lko];
        assign cabin_lkp_ack_out_mux[lko].hit = cabin_lkp_ack_hit_o[lko];
    end
endgenerate

    acd_trans_arb #(
    .ARB_TYPE            (0                      ),   //= 0,
    .REQ_NUM             (CABIN_NUM              ),   //= 2,
    .DATA_TYPE           (lkp_ack_out_t          ),   //= logic,
    .AXIVLDRDY           (1                      )    //= 1
    ) U_translate_ack_arb(
    .clk                    (clk                        ),
    .rstn                   (rstn                       ),
    .req_i                  (cabin_lkp_ack_valid_o      ),
    .req_prior_i            ({CABIN_NUM{1'b0}}          ),
    .data_i                 (cabin_lkp_ack_out_mux      ),
    .gnt_o                  (cabin_lkp_ack_ready_i      ),
    .req_o                  (lookup_ack_valid_o         ),
    .data_o                 (lkp_ack_out_muxed          ),
    .gnt_i                  (lookup_ack_ready_i         )
    );

//    assign lookup_ack_hit_o = |(cabin_lkp_ack_hit_o & cabin_lkp_ack_ready_i);
    assign lookup_ack_o     = lkp_ack_out_muxed.ack;
    assign lookup_ack_hit_o = lkp_ack_out_muxed.hit;


//=== cabin inst
genvar i;
generate
    for(i=0; i<CABIN_NUM; i++) begin : cabin_inst_gen
        assign cabin_lkp_req_i[i] = lookup_req_i;
        iommu_atd_ptc_mtlb_lkp_cabin #(
        .CACHE_TYPE                 (CACHE_TYPE                 ), // = 0, // 0:S2PTC, 1:S1PTC
        .LOOKUP_REQ_TYPE            (LOOKUP_REQ_TYPE            ), // = iommu_atd_cache_pkg::s2ptc_lookup_req_t  ,
        .LOOKUP_ACK_TYPE            (LOOKUP_ACK_TYPE            ), // = iommu_atd_cache_pkg::s2ptc_lookup_ack_t  ,
        .UPDATE_REQ_TYPE            (UPDATE_REQ_TYPE            ), // = iommu_atd_cache_pkg::s2ptc_update_req_t,
        .BANK_LKP_REQ_TYPE          (BANK_LKP_REQ_TYPE          ), // = iommu_atd_cache_pkg::s2ptc_bank_lkp_req_t,
        .BANK_LKP_ACK_TYPE          (BANK_LKP_ACK_TYPE          ), // = iommu_atd_cache_pkg::s2ptc_bank_lkp_ack_t,
        .CABIN_IDX_WIDTH            (CABIN_IDX_WIDTH            ), // = iommu_atd_cache_pkg::S2PTC_CABIN_LKP_IDX_WIDTH,
        .BANK_L0_IDX_WIDTH          (BANK_L0_IDX_WIDTH          ), // = iommu_atd_cache_pkg::S2PTC_BANK_L0_IDX_WIDTH,
        .BANK_L1_IDX_WIDTH          (BANK_L1_IDX_WIDTH          ), // = iommu_atd_cache_pkg::S2PTC_BANK_L1_IDX_WIDTH,
        .BANK_L2_IDX_WIDTH          (BANK_L2_IDX_WIDTH          ), // = iommu_atd_cache_pkg::S2PTC_BANK_L2_IDX_WIDTH,
        .BANK_L3_IDX_WIDTH          (BANK_L3_IDX_WIDTH          ), // = iommu_atd_cache_pkg::S2PTC_BANK_L3_IDX_WIDTH,
        .BANK_L4_IDX_WIDTH          (BANK_L4_IDX_WIDTH          ), // = iommu_atd_cache_pkg::S2PTC_BANK_L4_IDX_WIDTH,
        .BANK_L0_SET_IDX_WIDTH      (BANK_L0_SET_IDX_WIDTH      ), // = iommu_atd_cache_pkg::S2PTC_BANK_L0_SET_IDX_WIDTH,
        .BANK_L1_SET_IDX_WIDTH      (BANK_L1_SET_IDX_WIDTH      ), // = iommu_atd_cache_pkg::S2PTC_BANK_L1_SET_IDX_WIDTH,
        .BANK_L2_SET_IDX_WIDTH      (BANK_L2_SET_IDX_WIDTH      ), // = iommu_atd_cache_pkg::S2PTC_BANK_L2_SET_IDX_WIDTH,
        .BANK_L3_SET_IDX_WIDTH      (BANK_L3_SET_IDX_WIDTH      ), // = iommu_atd_cache_pkg::S2PTC_BANK_L3_SET_IDX_WIDTH,
        .BANK_L4_SET_IDX_WIDTH      (BANK_L4_SET_IDX_WIDTH      ), // = iommu_atd_cache_pkg::S2PTC_BANK_L4_SET_IDX_WIDTH,
        .SPARE_PARAM                (1'b0                       )  // = 0
        ) U_cabin(
        .clk                        (clk                            ),
        .rstn                       (rstn                           ),
        .cabin_idx                  (CABIN_IDX_WIDTH'(i)            ),
        .lkp_req_valid_i            (cabin_lkp_req_valid_i       [i]),
        .lkp_req_i                  (cabin_lkp_req_i             [i]),
        .lkp_ack_valid_o            (cabin_lkp_ack_valid_o       [i]),
        .lkp_ack_ready_i            (cabin_lkp_ack_ready_i       [i]),
        .lkp_ack_o                  (cabin_lkp_ack_o             [i]),
        .lkp_ack_hit_o              (cabin_lkp_ack_hit_o         [i]),
        .lkp2bank_req_valid_o       (cabin_lkp2bank_req[i].valid    ),   // [0]: BANK_L0, [1]: BANK_L1, [2]:BANK_L2
        .lkp2bank_req_ready_i       (cabin_lkp2bank_req[i].ready    ),
        .lkp2bank_req_o             (cabin_lkp2bank_req[i].req      ),
        .bank2lkp_ack_valid_i       (cabin_bank2lkp_ack[i].valid    ),
        .bank2lkp_ack_i             (cabin_bank2lkp_ack[i].ack      ),
        .valid_o                    (cabin_valid_o               [i]),
        .bank_valid_i               (bank_valid_i                   ),
        .csr_fctl_gxl_i             (csr_fctl_gxl_i                 ),
        .spare_in                   (1'b0                           )
        );

        iommu_acd_bus_handler_queue_entry_update #(.IDX_WIDTH(CABIN_IDX_WIDTH)) U_entry_valid_check(
            .valid_i    (cabin_valid_o              ),
            .update_i   (lookup_req_valid_i         ),
            .tag_i      (CABIN_IDX_WIDTH'(i)        ),
            .update_o   (cabin_lkp_req_valid_i[i]   )
        );
    end
endgenerate



endmodule
