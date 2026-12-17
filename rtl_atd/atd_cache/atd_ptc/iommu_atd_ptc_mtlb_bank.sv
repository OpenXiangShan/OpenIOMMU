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

module iommu_atd_ptc_mtlb_bank #(
    parameter   CACHE_TYPE                          = 0, // 0:S2PTC, 1:S1PTC
    parameter   BANK_TYPE                           = 3'b000,    // 00:l0  01:l1  10:l2
    parameter type          INVALID_REQ_TYPE                    = iommu_atd_cache_pkg::INVALID_REQ_TYPE,
    parameter type          LOOKUP_REQ_TYPE                     = iommu_atd_cache_pkg::s2ptc_lookup_req_t,
    parameter type          LOOKUP_ACK_TYPE                     = iommu_atd_cache_pkg::s2ptc_lookup_ack_t,
    parameter type          UPDATE_REQ_TYPE                     = iommu_atd_cache_pkg::s2ptc_update_req_t,
    parameter type          BANK_LKP_REQ_TYPE                   = iommu_atd_cache_pkg::s2ptc_bank_lkp_req_t,
    parameter type          BANK_LKP_ACK_TYPE                   = iommu_atd_cache_pkg::s2ptc_bank_lkp_ack_t,
    parameter type          BANK_UPD_REQ_TYPE                   = iommu_atd_cache_pkg::s2ptc_bank_upd_req_t,
    parameter type          BANK_UPD_ACK_TYPE                   = iommu_atd_cache_pkg::s2ptc_bank_upd_ack_t,
    parameter type          BANK_INV_REQ_TYPE                   = iommu_atd_cache_pkg::s2ptc_bank_inv_req_t,
    parameter type          BANK_INV_ACK_TYPE                   = iommu_atd_cache_pkg::s2ptc_bank_inv_ack_t,
    parameter   CABIN_LKP_IDX_WIDTH                 = iommu_atd_cache_pkg::S2PTC_CABIN_LKP_IDX_WIDTH,
    parameter   CABIN_UPD_IDX_WIDTH                 = iommu_atd_cache_pkg::S2PTC_CABIN_UPD_IDX_WIDTH,
    parameter   CABIN_INV_IDX_WIDTH                 = iommu_atd_cache_pkg::S2PTC_CABIN_INV_IDX_WIDTH,
    parameter   BANK_IDX_WIDTH                      = iommu_atd_cache_pkg::S2PTC_MAX_BANK_IDX_WIDTH,
    parameter   BANK_SET_IDX_WIDTH                  = iommu_atd_cache_pkg::S2PTC_MAX_BANK_SET_IDX_WIDTH,
    parameter   BANK_WAY_IDX_WIDTH                  = iommu_atd_cache_pkg::S2PTC_MAX_BANK_WAY_IDX_WIDTH,
    parameter   CABIN_LKP_NUM                       = 2**CABIN_LKP_IDX_WIDTH,
    parameter   CABIN_UPD_NUM                       = 2**CABIN_UPD_IDX_WIDTH,
    parameter   CABIN_INV_NUM                       = 2**CABIN_INV_IDX_WIDTH,
    parameter   BANK_NUM                            = 2**BANK_IDX_WIDTH,
    parameter   BANK_SET_NUM                        = 2**BANK_SET_IDX_WIDTH,
    parameter   BANK_WAY_NUM                        = 2**BANK_WAY_IDX_WIDTH,
    parameter type          MTLB_TAG_TYPE                       = iommu_atd_cache_pkg::s2ptc_mtlb_tag_t,
    parameter type          MTLB_ITAG_TYPE                      = iommu_atd_cache_pkg::s2ptc_mtlb_itag_t,
    parameter type          MTLB_UTAG_TYPE                      = iommu_atd_cache_pkg::s2ptc_mtlb_utag_t,
    parameter type          MTLB_DAT_TYPE                       = iommu_atd_cache_pkg::s2ptc_mtlb_dat_t_l,
    parameter   TECC_WIDTH                          = 6,
    parameter   DECC_WIDTH                          = 7,
    parameter   SPARE_PARAM                         = 0
)(
// IO
    input  logic                                                clk,
    input  logic                                                rstn,
    // LOOKUP INPUT                                             
    input  logic [CABIN_LKP_NUM-1:0]                            lkp_req_valid_i,
    output logic [CABIN_LKP_NUM-1:0]                            lkp_req_ready_o,
    input  BANK_LKP_REQ_TYPE [CABIN_LKP_NUM-1:0]                lkp_req_i,
    // UPDATE INPUT                                             
    input  logic [CABIN_UPD_NUM-1:0]                            upd_req_valid_i,
    output logic [CABIN_UPD_NUM-1:0]                            upd_req_ready_o,
    input  BANK_UPD_REQ_TYPE [CABIN_UPD_NUM-1:0]                upd_req_i,
    // INV INPUT                                                
    input  logic [CABIN_INV_NUM-1:0]                            inv_req_valid_i,
    output logic [CABIN_INV_NUM-1:0]                            inv_req_ready_o,
    input  BANK_INV_REQ_TYPE [CABIN_INV_NUM-1:0]                inv_req_i,
    // LOOKUP ACK                                               
    output logic [CABIN_LKP_NUM-1:0]                            lkp_ack_valid_o,
    output BANK_LKP_ACK_TYPE [CABIN_LKP_NUM-1:0]                lkp_ack_o,
    // UPDATE ACK                                               
    output logic [CABIN_UPD_NUM-1:0]                            upd_ack_valid_o,
    output BANK_UPD_ACK_TYPE [CABIN_UPD_NUM-1:0]                upd_ack_o,
    // INVALID ACK                                              
    output logic [CABIN_INV_NUM-1:0]                            inv_ack_valid_o,
    output BANK_INV_ACK_TYPE [CABIN_INV_NUM-1:0]                inv_ack_o,
    // RAM                                                      
    output logic [BANK_WAY_NUM-1:0]                             tram_cs_o   ,
    output logic [BANK_WAY_NUM-1:0]                             tram_wr_o   ,
    output logic [BANK_WAY_NUM-1:0] [BANK_SET_IDX_WIDTH-1:0]    tram_addr_o ,
    output MTLB_TAG_TYPE [BANK_WAY_NUM-1:0]                     tram_wdata_o,
    input  MTLB_TAG_TYPE  [BANK_WAY_NUM-1:0]                    tram_rdata_i,
    output logic [BANK_WAY_NUM-1:0]                             iram_cs_o   ,
    output logic [BANK_WAY_NUM-1:0]                             iram_wr_o   ,
    output logic [BANK_WAY_NUM-1:0] [BANK_SET_IDX_WIDTH-1:0]    iram_addr_o ,
    output MTLB_ITAG_TYPE [BANK_WAY_NUM-1:0]                    iram_wdata_o,
    input  MTLB_ITAG_TYPE [BANK_WAY_NUM-1:0]                    iram_rdata_i,
    output logic                                                uram_cs_o   ,
    output logic                                                uram_wr_o   ,
    output logic [BANK_SET_IDX_WIDTH-1:0]                       uram_addr_o ,
    output MTLB_UTAG_TYPE                                       uram_wdata_o,
    input  MTLB_UTAG_TYPE                                       uram_rdata_i,
    output logic [BANK_WAY_NUM-1:0]                             dram_cs_o   ,
    output logic [BANK_WAY_NUM-1:0]                             dram_wr_o   ,
    output logic [BANK_WAY_NUM-1:0] [BANK_SET_IDX_WIDTH-1:0]    dram_addr_o ,
    output MTLB_DAT_TYPE [BANK_WAY_NUM-1:0]                     dram_wdata_o,
    input  MTLB_DAT_TYPE  [BANK_WAY_NUM-1:0]                    dram_rdata_i,
    output logic [BANK_WAY_NUM-1:0] [TECC_WIDTH:0]              tram_wdata_ecc_o,
    output logic [BANK_WAY_NUM-1:0] [TECC_WIDTH:0]              iram_wdata_ecc_o,
    output logic [BANK_WAY_NUM-1:0] [DECC_WIDTH:0]              dram_wdata_ecc_o,
    input  logic [BANK_WAY_NUM-1:0] [TECC_WIDTH:0]              tram_rdata_ecc_i,
    input  logic [BANK_WAY_NUM-1:0] [TECC_WIDTH:0]              iram_rdata_ecc_i,
    input  logic [BANK_WAY_NUM-1:0] [DECC_WIDTH:0]              dram_rdata_ecc_i,
    // CFG                                                      
    input  logic                                                csr_fctl_gxl_i,
    input  logic                                                multi_hit_check_i,
    output logic                                                multi_hit_fault_o,
    output logic [1:0]                                          ecc_err_o,
    //                                                          
    input  logic                                                spare_in
);
//=== Declare ===
    typedef struct packed {
        logic [2:0]                                     typ; // 001: lkp, 010:upd, 100:inv
        logic [CABIN_LKP_NUM-1:0]                       lidx;
        logic [CABIN_UPD_NUM-1:0]                       uidx;
        logic [CABIN_INV_NUM-1:0]                       iidx;
        BANK_LKP_REQ_TYPE                               lkp;
        BANK_UPD_REQ_TYPE                               upd;
        BANK_INV_REQ_TYPE                               inv;
    } bank_req_t;

    logic                                               arb_lkp_req_valid;
    logic                                               arb_lkp_req_ready;
    BANK_LKP_REQ_TYPE                                   arb_lkp_req;

    logic                                               arb_upd_req_valid;
    logic                                               arb_upd_req_ready;
    BANK_UPD_REQ_TYPE                                   arb_upd_req;

    logic                                               arb_inv_req_valid;
    logic                                               arb_inv_req_ready;
    BANK_INV_REQ_TYPE                                   arb_inv_req;

    logic [3:0]                                         arb_bank_req_valid_unmux;
    logic [3:0]                                         arb_bank_req_ready_unmux;
    bank_req_t [3:0]                                    arb_bank_req_unmux;

    logic                                               arb_bank_req_valid_o;
    logic                                               arb_bank_req_ready_i;
    bank_req_t                                          arb_bank_req_o;

    logic                                               rd0_bank_req_valid_i;
    logic                                               rd0_bank_req_ready_o;
    bank_req_t                                          rd0_bank_req_i      ;
    logic                                               rd0_bank_req_valid_o;
    logic                                               rd0_bank_req_ready_i;
    bank_req_t                                          rd0_bank_req_o      ;
    logic [BANK_WAY_NUM-1:0]                            rd0_tram_cs_o       ;
    logic [BANK_WAY_NUM-1:0]                            rd0_tram_wr_o       ;
    logic [BANK_WAY_NUM-1:0] [BANK_SET_IDX_WIDTH-1:0]   rd0_tram_addr_o     ;
    logic [BANK_WAY_NUM-1:0]                            rd0_iram_cs_o       ;
    logic [BANK_WAY_NUM-1:0]                            rd0_iram_wr_o       ;
    logic [BANK_WAY_NUM-1:0] [BANK_SET_IDX_WIDTH-1:0]   rd0_iram_addr_o     ;
    logic [BANK_WAY_NUM-1:0]                            rd0_dram_cs_o       ;
    logic [BANK_WAY_NUM-1:0]                            rd0_dram_wr_o       ;
    logic [BANK_WAY_NUM-1:0] [BANK_SET_IDX_WIDTH-1:0]   rd0_dram_addr_o     ;
    logic                                               rd0_uram_cs_o       ;
    logic                                               rd0_uram_wr_o       ;
    logic [BANK_SET_IDX_WIDTH-1:0]                      rd0_uram_addr_o     ;

    logic                                               mt1_bank_req_valid_i;
    logic                                               mt1_bank_req_ready_o;
    bank_req_t                                          mt1_bank_req_i      ;
    logic                                               mt1_bank_req_valid_o;
    logic                                               mt1_bank_req_ready_i;
    bank_req_t                                          mt1_bank_req_o      ;
    logic [BANK_WAY_NUM-1:0]                            mt1_tag_valid_o     ;
    logic [BANK_WAY_NUM-1:0]                            mt1_tag_hit_o       ;
    MTLB_TAG_TYPE  [BANK_WAY_NUM-1:0]                   mt1_tag_o           ;
    MTLB_ITAG_TYPE [BANK_WAY_NUM-1:0]                   mt1_itag_o          ;
    MTLB_UTAG_TYPE                                      mt1_utag_o          ;
    logic [BANK_WAY_NUM-1:0]                            mt1_ram_valid_i     ;
    MTLB_TAG_TYPE  [BANK_WAY_NUM-1:0]                   mt1_tram_rdata_i    ;
    MTLB_ITAG_TYPE [BANK_WAY_NUM-1:0]                   mt1_iram_rdata_i    ;
    MTLB_UTAG_TYPE                                      mt1_uram_rdata_i    ;
    logic [BANK_WAY_NUM-1:0] [1:0]                      mt1_tram_rdata_err_i;
    logic [BANK_WAY_NUM-1:0] [1:0]                      mt1_iram_rdata_err_i;
    logic [BANK_WAY_NUM-1:0] [1:0]                      mt1_dram_rdata_err_i;
    logic [BANK_WAY_NUM-1:0] [1:0]                      mt1_err_o           ;

    logic                                               wr2_bank_req_valid_i;
    logic                                               wr2_bank_req_ready_o;
    bank_req_t                                          wr2_bank_req_i      ;
    logic                                               wr2_bank_req_valid_o;
    logic                                               wr2_bank_req_ready_i;
    bank_req_t                                          wr2_bank_req_o      ;
    logic [BANK_WAY_NUM-1:0]                            wr2_tag_valid_i     ;
    logic [BANK_WAY_NUM-1:0]                            wr2_tag_hit_i       ;
    MTLB_TAG_TYPE  [BANK_WAY_NUM-1:0]                   wr2_tag_i           ;
    MTLB_ITAG_TYPE [BANK_WAY_NUM-1:0]                   wr2_itag_i          ;
    MTLB_UTAG_TYPE                                      wr2_utag_i          ;
    logic                                               wr2_tag_valid_o     ;
    logic                                               wr2_tag_hit_o       ;
    MTLB_TAG_TYPE                                       wr2_tag_o           ;
    MTLB_ITAG_TYPE                                      wr2_itag_o          ;
    logic [BANK_WAY_NUM-1:0]                            wr2_tram_cs_o       ;
    logic [BANK_WAY_NUM-1:0]                            wr2_tram_wr_o       ;
    logic [BANK_WAY_NUM-1:0] [BANK_SET_IDX_WIDTH-1:0]   wr2_tram_addr_o     ;
    MTLB_TAG_TYPE [BANK_WAY_NUM-1:0]                    wr2_tram_wdata_o    ;
    logic [BANK_WAY_NUM-1:0]                            wr2_iram_cs_o       ;
    logic [BANK_WAY_NUM-1:0]                            wr2_iram_wr_o       ;
    logic [BANK_WAY_NUM-1:0] [BANK_SET_IDX_WIDTH-1:0]   wr2_iram_addr_o     ;
    MTLB_ITAG_TYPE [BANK_WAY_NUM-1:0]                   wr2_iram_wdata_o    ;
    logic                                               wr2_uram_cs_o       ;
    logic                                               wr2_uram_wr_o       ;
    logic [BANK_SET_IDX_WIDTH-1:0]                      wr2_uram_addr_o     ;
    MTLB_UTAG_TYPE                                      wr2_uram_wdata_o    ;
    logic [BANK_WAY_NUM-1:0]                            wr2_dram_cs_o       ;
    logic [BANK_WAY_NUM-1:0]                            wr2_dram_wr_o       ;
    logic [BANK_WAY_NUM-1:0] [BANK_SET_IDX_WIDTH-1:0]   wr2_dram_addr_o     ;
    MTLB_DAT_TYPE [BANK_WAY_NUM-1:0]                    wr2_dram_wdata_o    ;
    logic [BANK_WAY_NUM-1:0] [1:0]                      wr2_err_i           ;

    logic                                               ak3_bank_req_valid_i;
    logic                                               ak3_bank_req_ready_o;
    bank_req_t                                          ak3_bank_req_i      ;
    logic                                               ak3_tag_valid_i     ;
    logic                                               ak3_tag_hit_i       ;
    MTLB_TAG_TYPE                                       ak3_tag_i           ;
    MTLB_ITAG_TYPE                                      ak3_itag_i          ;
    logic [BANK_WAY_NUM-1:0]                            ak3_ram_valid_i     ;
    MTLB_DAT_TYPE  [BANK_WAY_NUM-1:0]                   ak3_dram_rdata_i    ;
    logic [CABIN_LKP_NUM-1:0]                           ak3_lkp_ack_valid_o ;
    BANK_LKP_ACK_TYPE [CABIN_LKP_NUM-1:0]               ak3_lkp_ack_o       ;
    logic [CABIN_UPD_NUM-1:0]                           ak3_upd_ack_valid_o ;
    BANK_UPD_ACK_TYPE [CABIN_UPD_NUM-1:0]               ak3_upd_ack_o       ;
    logic [CABIN_INV_NUM-1:0]                           ak3_inv_ack_valid_o ;
    BANK_INV_ACK_TYPE [CABIN_INV_NUM-1:0]               ak3_inv_ack_o       ;

    logic [BANK_WAY_NUM-1:0]                            mt1_ram_valid_i_fifo ;
    MTLB_TAG_TYPE  [BANK_WAY_NUM-1:0]                   mt1_tram_rdata_i_fifo;
    MTLB_ITAG_TYPE [BANK_WAY_NUM-1:0]                   mt1_iram_rdata_i_fifo;
    MTLB_UTAG_TYPE                                      mt1_uram_rdata_i_fifo;
    logic [BANK_WAY_NUM-1:0]                            mt1_ram_valid_i_raw;

    logic [BANK_WAY_NUM-1:0] [1:0]                      tram_rdata_err;
    logic [BANK_WAY_NUM-1:0] [1:0]                      iram_rdata_err;
    logic [BANK_WAY_NUM-1:0] [1:0]                      dram_rdata_err;

    logic [BANK_WAY_NUM-1:0] [1:0]                      mt1_tram_rdata_err_fifo;
    logic [BANK_WAY_NUM-1:0] [1:0]                      mt1_iram_rdata_err_fifo;
    logic [BANK_WAY_NUM-1:0] [1:0]                      mt1_dram_rdata_err_fifo;

    logic [1:0] [BANK_WAY_NUM-1:0]                      ecc_err_o_int;

 
//=== MainCode ===
//=== RAM out
    assign tram_cs_o    = ~(&wr2_tram_cs_o) ? wr2_tram_cs_o     : rd0_tram_cs_o;  //rd0_tram_cs_o   & wr2_tram_cs_o;
    assign tram_wr_o    = ~(&wr2_tram_cs_o) ? wr2_tram_wr_o     : rd0_tram_wr_o;  //rd0_tram_wr_o   & wr2_tram_wr_o;
    assign tram_addr_o  = ~(&wr2_tram_cs_o) ? wr2_tram_addr_o   : rd0_tram_addr_o;//rd0_tram_addr_o | wr2_tram_addr_o;
    assign tram_wdata_o = wr2_tram_wdata_o;
    assign iram_cs_o    = ~(&wr2_iram_cs_o) ? wr2_iram_cs_o     : rd0_iram_cs_o;  //rd0_iram_cs_o   & wr2_iram_cs_o;
    assign iram_wr_o    = ~(&wr2_iram_cs_o) ? wr2_iram_wr_o     : rd0_iram_wr_o;  //rd0_iram_wr_o   & wr2_iram_wr_o;
    assign iram_addr_o  = ~(&wr2_iram_cs_o) ? wr2_iram_addr_o   : rd0_iram_addr_o;//rd0_iram_addr_o | wr2_iram_addr_o;
    assign iram_wdata_o = wr2_iram_wdata_o;
    assign uram_cs_o    = ~(&wr2_uram_cs_o) ? wr2_uram_cs_o     : rd0_uram_cs_o;  //rd0_uram_cs_o   & wr2_uram_cs_o;
    assign uram_wr_o    = ~(&wr2_uram_cs_o) ? wr2_uram_wr_o     : rd0_uram_wr_o;  //rd0_uram_wr_o   & wr2_uram_wr_o;
    assign uram_addr_o  = ~(&wr2_uram_cs_o) ? wr2_uram_addr_o   : rd0_uram_addr_o;//rd0_uram_addr_o | wr2_uram_addr_o;
    assign uram_wdata_o = wr2_uram_wdata_o;
    assign dram_cs_o    = ~(&wr2_dram_cs_o) ? wr2_dram_cs_o     : rd0_dram_cs_o;
    assign dram_wr_o    = ~(&wr2_dram_cs_o) ? wr2_dram_wr_o     : rd0_dram_wr_o;
    assign dram_addr_o  = ~(&wr2_dram_cs_o) ? wr2_dram_addr_o   : rd0_dram_addr_o;
    assign dram_wdata_o = wr2_dram_wdata_o;

genvar i,ii;
generate
    for(i=0; i<BANK_WAY_NUM; i++) begin : way_gen
        if(TECC_WIDTH==0 | DECC_WIDTH==0) begin
            assign tram_wdata_ecc_o[i] = 'd0;
            assign iram_wdata_ecc_o[i] = 'd0;
            assign dram_wdata_ecc_o[i] = 'd0;
            assign tram_rdata_err  [i] = 'd0;
            assign iram_rdata_err  [i] = 'd0;
            assign dram_rdata_err  [i] = 'd0;
        end
        else begin
            acd_mtlb_ecc_enc #(
            .DATA_WIDTH         ($bits(tram_wdata_o[0])    ), // = 128,
            .ECC_WIDTH          (TECC_WIDTH              ), // = 8,
            .SPARE_PARAM        (                       )  // = 0
            ) U_tram_ecc_enc(
            .dat_i                  (tram_wdata_o       [i] ),
            .ecc_o                  (tram_wdata_ecc_o   [i] ),
            .spare_in               (1'b0               )
            );
            
            //acd_mtlb_ecc_enc #(
            // .DATA_WIDTH         ($bits(iram_wdata_o[0])    ), // = 128,
            // .ECC_WIDTH          (TECC_WIDTH              ), // = 8,
            // .SPARE_PARAM        (                       )  // = 0
            //) U_iram_ecc_enc(
            // .dat_i                  (iram_wdata_o       [i] ),
            // .ecc_o                  (iram_wdata_ecc_o   [i] ),
            // .spare_in               (1'b0               )
            //);
            assign iram_wdata_ecc_o[i] = 'd0;
            
            acd_mtlb_ecc_enc #(
            .DATA_WIDTH         ($bits(dram_wdata_o[0])    ), // = 128,
            .ECC_WIDTH          (DECC_WIDTH              ), // = 8,
            .SPARE_PARAM        (                       )  // = 0
            ) U_dram_ecc_enc(
            .dat_i                  (dram_wdata_o       [i] ),
            .ecc_o                  (dram_wdata_ecc_o   [i] ),
            .spare_in               (1'b0               )
            );
            
            acd_mtlb_ecc_dec #(
            .DATA_WIDTH         ($bits(tram_rdata_i[0])    ), // = 128,
            .ECC_WIDTH          (TECC_WIDTH              ), // = 8,
            .SPARE_PARAM        (1'b0                   )  // = 0
            ) U_tram_ecc_dec(
            .dat_i                  (tram_rdata_i       [i] ),
            .ecc_i                  (tram_rdata_ecc_i   [i] ),
            .dat_o                  (),
            .err_o                  (tram_rdata_err     [i] ),
            .spare_in               (1'b0               )
            );
            
            //acd_mtlb_ecc_dec #(
            // .DATA_WIDTH         ($bits(iram_rdata_i[0])    ), // = 128,
            // .ECC_WIDTH          (TECC_WIDTH              ), // = 8,
            // .SPARE_PARAM        (1'b0                   )  // = 0
            //) U_iram_ecc_dec(
            // .dat_i                  (iram_rdata_i       [i] ),
            // .ecc_i                  (iram_rdata_ecc_i   [i] ),
            // .dat_o                  (),
            // .err_o                  (iram_rdata_err     [i] ),
            // .spare_in               (1'b0               )
            //);
            assign iram_rdata_err[i] = 'd0;
            
            acd_mtlb_ecc_dec #(
            .DATA_WIDTH         ($bits(dram_rdata_i[0])    ), // = 128,
            .ECC_WIDTH          (DECC_WIDTH              ), // = 8,
            .SPARE_PARAM        (1'b0                   )  // = 0
            ) U_dram_ecc_dec(
            .dat_i                  (dram_rdata_i       [i] ),
            .ecc_i                  (dram_rdata_ecc_i   [i] ),
            .dat_o                  (),
            .err_o                  (dram_rdata_err     [i] ),
            .spare_in               (1'b0               )
            );
        end
    end
endgenerate


//=== ACK
    assign lkp_ack_valid_o = ak3_lkp_ack_valid_o;
    assign lkp_ack_o       = ak3_lkp_ack_o;
    assign upd_ack_valid_o = ak3_upd_ack_valid_o;
    assign upd_ack_o       = ak3_upd_ack_o;
    assign inv_ack_valid_o = ak3_inv_ack_valid_o;
    assign inv_ack_o       = ak3_inv_ack_o;


//=== ecc_err_o
    always@(*) begin
        for(int unsigned ei=0; ei<BANK_WAY_NUM; ei++) begin
            ecc_err_o_int[0][ei] = wr2_err_i[ei][0] & wr2_bank_req_valid_i & wr2_bank_req_ready_o;
            ecc_err_o_int[1][ei] = wr2_err_i[ei][1] & wr2_bank_req_valid_i & wr2_bank_req_ready_o;
        end
    end

    always@(posedge clk or negedge rstn) begin
        if(~rstn) begin
            ecc_err_o <= 2'b00;
        end
        else begin
            ecc_err_o[0] <= |ecc_err_o_int[0];
            ecc_err_o[1] <= |ecc_err_o_int[1];
        end
    end


//=== ARB inst
//=== LKP arb
    acd_trans_arb #(
    .ARB_TYPE       (1                  ), // = 0,
    .REQ_NUM        (CABIN_LKP_NUM      ), // = 2,
    .DATA_TYPE      (BANK_LKP_REQ_TYPE  ), // = logic,
    .AXIVLDRDY      (1                  )  // = 1
    ) U_lkp_arb(                                          
    .clk                (clk                ),
    .rstn               (rstn               ),
    .req_i              (lkp_req_valid_i    ),
    .req_prior_i        (CABIN_LKP_NUM'(0)  ),
    .data_i             (lkp_req_i          ),
    .gnt_o              (lkp_req_ready_o    ),
    .req_o              (arb_lkp_req_valid  ),
    .data_o             (arb_lkp_req        ),
    .gnt_i              (arb_lkp_req_ready  )
    );
    assign arb_bank_req_valid_unmux[2]  = arb_lkp_req_valid;
    assign arb_lkp_req_ready            = arb_bank_req_ready_unmux[2];
    assign arb_bank_req_unmux[2].typ    = 3'b001;
    assign arb_bank_req_unmux[2].lidx   = lkp_req_ready_o;
    assign arb_bank_req_unmux[2].uidx   = 'd0;
    assign arb_bank_req_unmux[2].iidx   = 'd0;
    assign arb_bank_req_unmux[2].lkp    = arb_lkp_req;
    assign arb_bank_req_unmux[2].upd    = 'd0;
    assign arb_bank_req_unmux[2].inv    = 'd0;
//=== UPD arb
    acd_trans_arb #(
    .ARB_TYPE       (1                  ), // = 0,
    .REQ_NUM        (CABIN_UPD_NUM      ), // = 2,
    .DATA_TYPE      (BANK_UPD_REQ_TYPE  ), // = logic,
    .AXIVLDRDY      (1                  )  // = 1
    ) U_upd_arb(                                          
    .clk                (clk                ),
    .rstn               (rstn               ),
    .req_i              (upd_req_valid_i    ),
    .req_prior_i        (CABIN_UPD_NUM'(0)  ),
    .data_i             (upd_req_i          ),
    .gnt_o              (upd_req_ready_o    ),
    .req_o              (arb_upd_req_valid  ),
    .data_o             (arb_upd_req        ),
    .gnt_i              (arb_upd_req_ready  )
    );
    assign arb_bank_req_valid_unmux[0]  = arb_upd_req_valid;
    assign arb_upd_req_ready            = arb_bank_req_ready_unmux[0];
    assign arb_bank_req_unmux[0].typ    = 3'b010;
    assign arb_bank_req_unmux[0].lidx   = 'd0;
    assign arb_bank_req_unmux[0].uidx   = upd_req_ready_o;
    assign arb_bank_req_unmux[0].iidx   = 'd0;
    assign arb_bank_req_unmux[0].lkp    = 'd0;
    assign arb_bank_req_unmux[0].upd    = arb_upd_req;
    assign arb_bank_req_unmux[0].inv    = 'd0;
//=== INV arb
    acd_trans_arb #(
    .ARB_TYPE       (1                  ), // = 0,
    .REQ_NUM        (CABIN_INV_NUM      ), // = 2,
    .DATA_TYPE      (BANK_INV_REQ_TYPE  ), // = logic,
    .AXIVLDRDY      (1                  )  // = 1
    ) U_inv_arb(                                          
    .clk                (clk                ),
    .rstn               (rstn               ),
    .req_i              (inv_req_valid_i    ),
    .req_prior_i        (CABIN_INV_NUM'(0)  ),
    .data_i             (inv_req_i          ),
    .gnt_o              (inv_req_ready_o    ),
    .req_o              (arb_inv_req_valid  ),
    .data_o             (arb_inv_req        ),
    .gnt_i              (arb_inv_req_ready  )
    );
    assign arb_bank_req_valid_unmux[1]  = arb_inv_req_valid;
    assign arb_inv_req_ready            = arb_bank_req_ready_unmux[1];
    assign arb_bank_req_unmux[1].typ    = 3'b100;
    assign arb_bank_req_unmux[1].lidx   = 'd0;
    assign arb_bank_req_unmux[1].uidx   = 'd0;
    assign arb_bank_req_unmux[1].iidx   = inv_req_ready_o;
    assign arb_bank_req_unmux[1].lkp    = 'd0;
    assign arb_bank_req_unmux[1].upd    = 'd0;
    assign arb_bank_req_unmux[1].inv    = arb_inv_req;
//=== Final arb
    assign arb_bank_req_valid_unmux[3]  = 'd0;
    assign arb_bank_req_unmux[3]        = 'd0;

    acd_trans_arb #(
    .ARB_TYPE       (0                  ), // = 0,
    .REQ_NUM        (4                  ), // = 2,
    .DATA_TYPE      (bank_req_t         ), // = logic,
    .AXIVLDRDY      (1                  )  // = 1
    ) U_bank_req_arb(                                          
    .clk                (clk                        ),
    .rstn               (rstn                       ),
    .req_i              (arb_bank_req_valid_unmux   ),
    .req_prior_i        (4'(0)                      ),
    .data_i             (arb_bank_req_unmux         ),
    .gnt_o              (arb_bank_req_ready_unmux   ),
    .req_o              (arb_bank_req_valid_o       ),
    .data_o             (arb_bank_req_o             ),
    .gnt_i              (arb_bank_req_ready_i       )
    );


//=== RD0 inst
    assign rd0_bank_req_valid_i = arb_bank_req_valid_o;
    assign arb_bank_req_ready_i = rd0_bank_req_ready_o;
    assign rd0_bank_req_i       = arb_bank_req_o;

    iommu_atd_ptc_mtlb_bank_rd0 #(
    .BANK_TYPE                          (BANK_TYPE                          ), // = 3'b00,
    .BANK_REQ_TYPE                      (bank_req_t                         ), // = iommu_atd_cache_pkg::s2ptc_bank_req_t,
    .INVALID_REQ_TYPE                   (INVALID_REQ_TYPE                   ), // = iommu_atd_cache_pkg::INVALID_REQ_TYPE,
    .LOOKUP_REQ_TYPE                    (LOOKUP_REQ_TYPE                    ), // = iommu_atd_cache_pkg::s2ptc_lookup_req_t,
    .LOOKUP_ACK_TYPE                    (LOOKUP_ACK_TYPE                    ), // = iommu_atd_cache_pkg::s2ptc_lookup_ack_t,
    .UPDATE_REQ_TYPE                    (UPDATE_REQ_TYPE                    ), // = iommu_atd_cache_pkg::s2ptc_update_req_t,
    .BANK_LKP_REQ_TYPE                  (BANK_LKP_REQ_TYPE                  ), // = iommu_atd_cache_pkg::s2ptc_bank_lkp_req_t,
    .BANK_LKP_ACK_TYPE                  (BANK_LKP_ACK_TYPE                  ), // = iommu_atd_cache_pkg::s2ptc_bank_lkp_ack_t,
    .BANK_UPD_REQ_TYPE                  (BANK_UPD_REQ_TYPE                  ), // = iommu_atd_cache_pkg::s2ptc_bank_upd_req_t,
    .BANK_UPD_ACK_TYPE                  (BANK_UPD_ACK_TYPE                  ), // = iommu_atd_cache_pkg::s2ptc_bank_upd_ack_t,
    .BANK_INV_REQ_TYPE                  (BANK_INV_REQ_TYPE                  ), // = iommu_atd_cache_pkg::s2ptc_bank_inv_req_t,
    .BANK_INV_ACK_TYPE                  (BANK_INV_ACK_TYPE                  ), // = iommu_atd_cache_pkg::s2ptc_bank_inv_ack_t,
    .CABIN_LKP_IDX_WIDTH                (CABIN_LKP_IDX_WIDTH                ), // = 3,
    .CABIN_UPD_IDX_WIDTH                (CABIN_UPD_IDX_WIDTH                ), // = 2,
    .CABIN_INV_IDX_WIDTH                (CABIN_INV_IDX_WIDTH                ), // = 1,
    .BANK_IDX_WIDTH                     (BANK_IDX_WIDTH                     ), // = 3,
    .BANK_SET_IDX_WIDTH                 (BANK_SET_IDX_WIDTH                 ), // = 3,
    .BANK_WAY_IDX_WIDTH                 (BANK_WAY_IDX_WIDTH                 ), // = 3,
    .SPARE_PARAM                        (1'b0                               )  // = 0
    ) U_rd0(                                                              
    .clk                                (clk                                ),
    .rstn                               (rstn                               ),
    .bank_req_valid_i                   (rd0_bank_req_valid_i               ),
    .bank_req_ready_o                   (rd0_bank_req_ready_o               ),
    .bank_req_i                         (rd0_bank_req_i                     ),
    .bank_req_valid_o                   (rd0_bank_req_valid_o               ),
    .bank_req_ready_i                   (rd0_bank_req_ready_i               ),
    .bank_req_o                         (rd0_bank_req_o                     ),
    .tram_cs_o                          (rd0_tram_cs_o                      ),  //active low
    .tram_wr_o                          (rd0_tram_wr_o                      ),  //0:W, 1:R
    .tram_addr_o                        (rd0_tram_addr_o                    ),
    .iram_cs_o                          (rd0_iram_cs_o                      ),
    .iram_wr_o                          (rd0_iram_wr_o                      ),
    .iram_addr_o                        (rd0_iram_addr_o                    ),
    .dram_cs_o                          (rd0_dram_cs_o                      ),
    .dram_wr_o                          (rd0_dram_wr_o                      ),
    .dram_addr_o                        (rd0_dram_addr_o                    ),
    .uram_cs_o                          (rd0_uram_cs_o                      ),
    .uram_wr_o                          (rd0_uram_wr_o                      ),
    .uram_addr_o                        (rd0_uram_addr_o                    ),
    .spare_in                           (1'b0                               )
    );


//=== MATCH1 inst
    always@(posedge clk or negedge rstn) begin
        if(~rstn)
            mt1_ram_valid_i_raw <= 'd0;
        else
            mt1_ram_valid_i_raw <= ~rd0_tram_cs_o;
    end
    
    always@(posedge clk or negedge rstn) begin
        if(~rstn) begin
            mt1_ram_valid_i_fifo    <= 'd0;
            mt1_tram_rdata_i_fifo   <= 'd0;
            mt1_iram_rdata_i_fifo   <= 'd0;
            mt1_uram_rdata_i_fifo   <= 'd0;
            mt1_tram_rdata_err_fifo <= 'd0;
            mt1_iram_rdata_err_fifo <= 'd0;
            mt1_dram_rdata_err_fifo <= 'd0;
        end
        else begin
            if(rd0_bank_req_valid_o & ~rd0_bank_req_ready_i) begin
                mt1_ram_valid_i_fifo    <= mt1_ram_valid_i_raw;
                mt1_tram_rdata_i_fifo   <= tram_rdata_i;
                mt1_iram_rdata_i_fifo   <= iram_rdata_i;
                mt1_uram_rdata_i_fifo   <= uram_rdata_i;
                mt1_tram_rdata_err_fifo <= tram_rdata_err;
                mt1_iram_rdata_err_fifo <= iram_rdata_err;
                mt1_dram_rdata_err_fifo <= dram_rdata_err;
            end
            else if(|mt1_ram_valid_i_fifo & mt1_bank_req_valid_i & mt1_bank_req_ready_o)
                mt1_ram_valid_i_fifo  <= 'd0;
        end
    end

    assign mt1_bank_req_valid_i = rd0_bank_req_valid_o;
    assign rd0_bank_req_ready_i = mt1_bank_req_ready_o;
    assign mt1_bank_req_i       = rd0_bank_req_o;
    assign mt1_ram_valid_i      = mt1_ram_valid_i_raw | mt1_ram_valid_i_fifo;

genvar mt1ing;
generate
    for(mt1ing=0; mt1ing<BANK_WAY_NUM; mt1ing++) begin : mt1_in_gen
        assign mt1_tram_rdata_i[mt1ing]     = mt1_ram_valid_i_fifo[mt1ing] ? mt1_tram_rdata_i_fifo[mt1ing]  : tram_rdata_i[mt1ing];
        assign mt1_iram_rdata_i[mt1ing]     = mt1_ram_valid_i_fifo[mt1ing] ? mt1_iram_rdata_i_fifo[mt1ing]  : iram_rdata_i[mt1ing];
        assign mt1_tram_rdata_err_i[mt1ing] = mt1_ram_valid_i_fifo[mt1ing] ? mt1_tram_rdata_err_fifo[mt1ing]: tram_rdata_err[mt1ing];
        assign mt1_iram_rdata_err_i[mt1ing] = mt1_ram_valid_i_fifo[mt1ing] ? mt1_iram_rdata_err_fifo[mt1ing]: iram_rdata_err[mt1ing];
        assign mt1_dram_rdata_err_i[mt1ing] = mt1_ram_valid_i_fifo[mt1ing] ? mt1_dram_rdata_err_fifo[mt1ing]: dram_rdata_err[mt1ing];
    end
    assign mt1_uram_rdata_i     = (|mt1_ram_valid_i_fifo) ? mt1_uram_rdata_i_fifo  : uram_rdata_i;
endgenerate
    iommu_atd_ptc_mtlb_bank_match1 #(
    .CACHE_TYPE                         (CACHE_TYPE                         ), // = 0, // 0:S2PTC, 1:S1PTC
    .BANK_TYPE                          (BANK_TYPE                          ), // = 3'b00,
    .INVALID_REQ_TYPE                   (INVALID_REQ_TYPE                   ), // = iommu_atd_cache_pkg::INVALID_REQ_TYPE,
    .BANK_REQ_TYPE                      (bank_req_t                         ), // = iommu_atd_cache_pkg::s2ptc_bank_req_t,
    .LOOKUP_REQ_TYPE                    (LOOKUP_REQ_TYPE                    ), // = iommu_atd_cache_pkg::s2ptc_lookup_req_t,
    .LOOKUP_ACK_TYPE                    (LOOKUP_ACK_TYPE                    ), // = iommu_atd_cache_pkg::s2ptc_lookup_ack_t,
    .UPDATE_REQ_TYPE                    (UPDATE_REQ_TYPE                    ), // = iommu_atd_cache_pkg::s2ptc_update_req_t,
    .BANK_LKP_REQ_TYPE                  (BANK_LKP_REQ_TYPE                  ), // = iommu_atd_cache_pkg::s2ptc_bank_lkp_req_t,
    .BANK_LKP_ACK_TYPE                  (BANK_LKP_ACK_TYPE                  ), // = iommu_atd_cache_pkg::s2ptc_bank_lkp_ack_t,
    .BANK_UPD_REQ_TYPE                  (BANK_UPD_REQ_TYPE                  ), // = iommu_atd_cache_pkg::s2ptc_bank_upd_req_t,
    .BANK_UPD_ACK_TYPE                  (BANK_UPD_ACK_TYPE                  ), // = iommu_atd_cache_pkg::s2ptc_bank_upd_ack_t,
    .BANK_INV_REQ_TYPE                  (BANK_INV_REQ_TYPE                  ), // = iommu_atd_cache_pkg::s2ptc_bank_inv_req_t,
    .BANK_INV_ACK_TYPE                  (BANK_INV_ACK_TYPE                  ), // = iommu_atd_cache_pkg::s2ptc_bank_inv_ack_t,
    .CABIN_LKP_IDX_WIDTH                (CABIN_LKP_IDX_WIDTH                ), // = 3,
    .CABIN_UPD_IDX_WIDTH                (CABIN_UPD_IDX_WIDTH                ), // = 2,
    .CABIN_INV_IDX_WIDTH                (CABIN_INV_IDX_WIDTH                ), // = 1,
    .BANK_IDX_WIDTH                     (BANK_IDX_WIDTH                     ), // = 3,
    .BANK_SET_IDX_WIDTH                 (BANK_SET_IDX_WIDTH                 ), // = 3,
    .BANK_WAY_IDX_WIDTH                 (BANK_WAY_IDX_WIDTH                 ), // = 3,
    .MTLB_TAG_TYPE                      (MTLB_TAG_TYPE                      ), // = iommu_atd_cache_pkg::s2ptc_mtlb_tag_t,
    .MTLB_ITAG_TYPE                     (MTLB_ITAG_TYPE                     ), // = iommu_atd_cache_pkg::s2ptc_mtlb_itag_t,
    .MTLB_UTAG_TYPE                     (MTLB_UTAG_TYPE                     ), // = iommu_atd_cache_pkg::s2ptc_mtlb_utag_t,
    .SPARE_PARAM                        (SPARE_PARAM                        )  // = 0
    ) U_mt1(                                                              
    .clk                                (clk                                ),
    .rstn                               (rstn                               ),
    .bank_req_valid_i                   (mt1_bank_req_valid_i               ),
    .bank_req_ready_o                   (mt1_bank_req_ready_o               ),
    .bank_req_i                         (mt1_bank_req_i                     ),
    .bank_req_valid_o                   (mt1_bank_req_valid_o               ),
    .bank_req_ready_i                   (mt1_bank_req_ready_i               ),
    .bank_req_o                         (mt1_bank_req_o                     ),
    .tag_valid_o                        (mt1_tag_valid_o                    ),
    .tag_hit_o                          (mt1_tag_hit_o                      ),
    .tag_o                              (mt1_tag_o                          ),
    .itag_o                             (mt1_itag_o                         ),
    .utag_o                             (mt1_utag_o                         ),
    .err_o                              (mt1_err_o                          ),
    .ram_valid_i                        (mt1_ram_valid_i                    ),
    .tram_rdata_i                       (mt1_tram_rdata_i                   ),
    .iram_rdata_i                       (mt1_iram_rdata_i                   ),
    .uram_rdata_i                       (mt1_uram_rdata_i                   ),
    .tram_rdata_err_i                   (mt1_tram_rdata_err_i               ),
    .iram_rdata_err_i                   (mt1_iram_rdata_err_i               ),
    .dram_rdata_err_i                   (mt1_dram_rdata_err_i               ),
    .csr_fctl_gxl_i                     (csr_fctl_gxl_i                     ),
    .multi_hit_check_i                  (multi_hit_check_i                  ),
    .multi_hit_fault_o                  (multi_hit_fault_o                  ),
    .spare_in                           (1'b0                               )
    );


//=== WR2 inst
    assign wr2_bank_req_valid_i = mt1_bank_req_valid_o;
    assign mt1_bank_req_ready_i = wr2_bank_req_ready_o;
    assign wr2_bank_req_i       = mt1_bank_req_o;
    assign wr2_tag_valid_i      = mt1_tag_valid_o;
    assign wr2_tag_hit_i        = mt1_tag_hit_o;
    assign wr2_tag_i            = mt1_tag_o;
    assign wr2_itag_i           = mt1_itag_o;
    assign wr2_utag_i           = mt1_utag_o;
    assign wr2_err_i            = mt1_err_o;

    iommu_atd_ptc_mtlb_bank_wr2 #(
    .CACHE_TYPE                         (CACHE_TYPE                         ), //= 0, // 0:S2PTC, 1:S1PTC
    .BANK_TYPE                          (BANK_TYPE                          ), // = 3'b000,
    .BANK_REQ_TYPE                      (bank_req_t                         ), // = iommu_atd_cache_pkg::s2ptc_bank_req_t,
    .INVALID_REQ_TYPE                   (INVALID_REQ_TYPE                   ), // = iommu_atd_cache_pkg::INVALID_REQ_TYPE,
    .LOOKUP_REQ_TYPE                    (LOOKUP_REQ_TYPE                    ), // = iommu_atd_cache_pkg::s2ptc_lookup_req_t,
    .LOOKUP_ACK_TYPE                    (LOOKUP_ACK_TYPE                    ), // = iommu_atd_cache_pkg::s2ptc_lookup_ack_t,
    .UPDATE_REQ_TYPE                    (UPDATE_REQ_TYPE                    ), // = iommu_atd_cache_pkg::s2ptc_update_req_t,
    .BANK_LKP_REQ_TYPE                  (BANK_LKP_REQ_TYPE                  ), // = iommu_atd_cache_pkg::s2ptc_bank_lkp_req_t,
    .BANK_LKP_ACK_TYPE                  (BANK_LKP_ACK_TYPE                  ), // = iommu_atd_cache_pkg::s2ptc_bank_lkp_ack_t,
    .BANK_UPD_REQ_TYPE                  (BANK_UPD_REQ_TYPE                  ), // = iommu_atd_cache_pkg::s2ptc_bank_upd_req_t,
    .BANK_UPD_ACK_TYPE                  (BANK_UPD_ACK_TYPE                  ), // = iommu_atd_cache_pkg::s2ptc_bank_upd_ack_t,
    .BANK_INV_REQ_TYPE                  (BANK_INV_REQ_TYPE                  ), // = iommu_atd_cache_pkg::s2ptc_bank_inv_req_t,
    .BANK_INV_ACK_TYPE                  (BANK_INV_ACK_TYPE                  ), // = iommu_atd_cache_pkg::s2ptc_bank_inv_ack_t,
    .CABIN_LKP_IDX_WIDTH                (CABIN_LKP_IDX_WIDTH                ), // = 3,
    .CABIN_UPD_IDX_WIDTH                (CABIN_UPD_IDX_WIDTH                ), // = 2,
    .CABIN_INV_IDX_WIDTH                (CABIN_INV_IDX_WIDTH                ), // = 1,
    .BANK_IDX_WIDTH                     (BANK_IDX_WIDTH                     ), // = 3,
    .BANK_SET_IDX_WIDTH                 (BANK_SET_IDX_WIDTH                 ), // = 3,
    .BANK_WAY_IDX_WIDTH                 (BANK_WAY_IDX_WIDTH                 ), // = 3,
    .MTLB_TAG_TYPE                      (MTLB_TAG_TYPE                      ), // = iommu_atd_cache_pkg::s2ptc_mtlb_tag_t,
    .MTLB_ITAG_TYPE                     (MTLB_ITAG_TYPE                     ), // = iommu_atd_cache_pkg::s2ptc_mtlb_itag_t,
    .MTLB_UTAG_TYPE                     (MTLB_UTAG_TYPE                     ), // = iommu_atd_cache_pkg::s2ptc_mtlb_utag_t,
    .MTLB_DAT_TYPE                      (MTLB_DAT_TYPE                      ), // = iommu_atd_cache_pkg::s2ptc_mtlb_dat_t_l,
    .SPARE_PARAM                        (1'b0                               )  // = 0
    ) U_wr2(                                                              
    .clk                                (clk                                ),
    .rstn                               (rstn                               ),
    .bank_req_valid_i                   (wr2_bank_req_valid_i               ),
    .bank_req_ready_o                   (wr2_bank_req_ready_o               ),
    .bank_req_i                         (wr2_bank_req_i                     ),
    .bank_req_valid_o                   (wr2_bank_req_valid_o               ),
    .bank_req_ready_i                   (wr2_bank_req_ready_i               ),
    .bank_req_o                         (wr2_bank_req_o                     ),
    .tag_valid_i                        (wr2_tag_valid_i                    ),
    .tag_hit_i                          (wr2_tag_hit_i                      ),
    .tag_i                              (wr2_tag_i                          ),
    .itag_i                             (wr2_itag_i                         ),
    .utag_i                             (wr2_utag_i                         ),
    .err_i                              (wr2_err_i                          ),
    .tag_valid_o                        (wr2_tag_valid_o                    ),
    .tag_hit_o                          (wr2_tag_hit_o                      ),
    .tag_o                              (wr2_tag_o                          ),
    .itag_o                             (wr2_itag_o                         ),
    .tram_cs_o                          (wr2_tram_cs_o                      ),
    .tram_wr_o                          (wr2_tram_wr_o                      ),
    .tram_addr_o                        (wr2_tram_addr_o                    ),
    .tram_wdata_o                       (wr2_tram_wdata_o                   ),
    .iram_cs_o                          (wr2_iram_cs_o                      ),
    .iram_wr_o                          (wr2_iram_wr_o                      ),
    .iram_addr_o                        (wr2_iram_addr_o                    ),
    .iram_wdata_o                       (wr2_iram_wdata_o                   ),
    .uram_cs_o                          (wr2_uram_cs_o                      ),
    .uram_wr_o                          (wr2_uram_wr_o                      ),
    .uram_addr_o                        (wr2_uram_addr_o                    ),
    .uram_wdata_o                       (wr2_uram_wdata_o                   ),
    .dram_cs_o                          (wr2_dram_cs_o                      ),
    .dram_wr_o                          (wr2_dram_wr_o                      ),
    .dram_addr_o                        (wr2_dram_addr_o                    ),
    .dram_wdata_o                       (wr2_dram_wdata_o                   ),
    .spare_in                           (1'b0                               )
    );


//=== ACK3 inst
    always@(posedge clk or negedge rstn) begin
        if(~rstn)
            ak3_ram_valid_i <= 1'b0;
        else
            ak3_ram_valid_i <= ~wr2_dram_cs_o & wr2_dram_wr_o;
    end
    assign ak3_bank_req_valid_i = wr2_bank_req_valid_o;
    assign wr2_bank_req_ready_i = ak3_bank_req_ready_o;
    assign ak3_bank_req_i       = wr2_bank_req_o;
    assign ak3_tag_valid_i      = wr2_tag_valid_o;
    assign ak3_tag_hit_i        = wr2_tag_hit_o;
    assign ak3_tag_i            = wr2_tag_o;
    assign ak3_itag_i           = wr2_itag_o;
    assign ak3_dram_rdata_i     = dram_rdata_i;

    iommu_atd_ptc_mtlb_bank_ack3 #(
    .CACHE_TYPE                         (CACHE_TYPE                         ), // = 0, // 0:S2PTC, 1:S1PTC
    .BANK_TYPE                          (BANK_TYPE                          ), // = 3'b00,
    .BANK_REQ_TYPE                      (bank_req_t                         ), // = iommu_atd_cache_pkg::s2ptc_bank_req_t,
    .INVALID_REQ_TYPE                   (INVALID_REQ_TYPE                   ), // = iommu_atd_cache_pkg::INVALID_REQ_TYPE,
    .LOOKUP_REQ_TYPE                    (LOOKUP_REQ_TYPE                    ), // = iommu_atd_cache_pkg::s2ptc_lookup_req_t,
    .LOOKUP_ACK_TYPE                    (LOOKUP_ACK_TYPE                    ), // = iommu_atd_cache_pkg::s2ptc_lookup_ack_t,
    .UPDATE_REQ_TYPE                    (UPDATE_REQ_TYPE                    ), // = iommu_atd_cache_pkg::s2ptc_update_req_t,
    .BANK_LKP_REQ_TYPE                  (BANK_LKP_REQ_TYPE                  ), // = iommu_atd_cache_pkg::s2ptc_bank_lkp_req_t,
    .BANK_LKP_ACK_TYPE                  (BANK_LKP_ACK_TYPE                  ), // = iommu_atd_cache_pkg::s2ptc_bank_lkp_ack_t,
    .BANK_UPD_REQ_TYPE                  (BANK_UPD_REQ_TYPE                  ), // = iommu_atd_cache_pkg::s2ptc_bank_upd_req_t,
    .BANK_UPD_ACK_TYPE                  (BANK_UPD_ACK_TYPE                  ), // = iommu_atd_cache_pkg::s2ptc_bank_upd_ack_t,
    .BANK_INV_REQ_TYPE                  (BANK_INV_REQ_TYPE                  ), // = iommu_atd_cache_pkg::s2ptc_bank_inv_req_t,
    .BANK_INV_ACK_TYPE                  (BANK_INV_ACK_TYPE                  ), // = iommu_atd_cache_pkg::s2ptc_bank_inv_ack_t,
    .CABIN_LKP_IDX_WIDTH                (CABIN_LKP_IDX_WIDTH                ), // = 3,
    .CABIN_UPD_IDX_WIDTH                (CABIN_UPD_IDX_WIDTH                ), // = 2,
    .CABIN_INV_IDX_WIDTH                (CABIN_INV_IDX_WIDTH                ), // = 1,
    .BANK_IDX_WIDTH                     (BANK_IDX_WIDTH                     ), // = 3,
    .BANK_SET_IDX_WIDTH                 (BANK_SET_IDX_WIDTH                 ), // = 3,
    .BANK_WAY_IDX_WIDTH                 (BANK_WAY_IDX_WIDTH                 ), // = 3,
    .MTLB_TAG_TYPE                      (MTLB_TAG_TYPE                      ), // = iommu_atd_cache_pkg::s2ptc_mtlb_tag_t,
    .MTLB_ITAG_TYPE                     (MTLB_ITAG_TYPE                     ), // = iommu_atd_cache_pkg::s2ptc_mtlb_itag_t,
    .MTLB_UTAG_TYPE                     (MTLB_UTAG_TYPE                     ), // = iommu_atd_cache_pkg::s2ptc_mtlb_utag_t,
    .MTLB_DAT_TYPE                      (MTLB_DAT_TYPE                      ), // = iommu_atd_cache_pkg::s2ptc_mtlb_dat_t_l,
    .SPARE_PARAM                        (1'b0                               )  // = 0
    ) U_ak3(                                                              
    .clk                                (clk                                ),
    .rstn                               (rstn                               ),
    .bank_req_valid_i                   (ak3_bank_req_valid_i               ),
    .bank_req_ready_o                   (ak3_bank_req_ready_o               ),
    .bank_req_i                         (ak3_bank_req_i                     ),
    .tag_valid_i                        (ak3_tag_valid_i                    ),
    .tag_hit_i                          (ak3_tag_hit_i                      ),
    .tag_i                              (ak3_tag_i                          ),
    .itag_i                             (ak3_itag_i                         ),
    .ram_valid_i                        (ak3_ram_valid_i                    ),
    .dram_rdata_i                       (ak3_dram_rdata_i                   ),
    .lkp_ack_valid_o                    (ak3_lkp_ack_valid_o                ),
    .lkp_ack_o                          (ak3_lkp_ack_o                      ),
    .upd_ack_valid_o                    (ak3_upd_ack_valid_o                ),
    .upd_ack_o                          (ak3_upd_ack_o                      ),
    .inv_ack_valid_o                    (ak3_inv_ack_valid_o                ),
    .inv_ack_o                          (ak3_inv_ack_o                      ),
    .spare_in                           (1'b0                               )
    );


endmodule
