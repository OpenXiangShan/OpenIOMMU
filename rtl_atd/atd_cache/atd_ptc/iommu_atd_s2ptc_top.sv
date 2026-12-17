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

module iommu_atd_s2ptc_top #(
    parameter   CACHE_TYPE                                          = 0, // 0:S2TC, 1:S1PTC
    parameter   TLB_QIDX_WIDTH                                      = iommu_atd_cache_pkg::S2PTC_TLB_QIDX_WIDTH,
    parameter   TLB_QUEUE_DEPTH                                     = 2**TLB_QIDX_WIDTH,
    parameter type          INVALID_REQ_TYPE                        = iommu_atd_cache_pkg::INVALID_REQ_TYPE,
    parameter type          LOOKUP_REQ_TYPE                         = iommu_atd_cache_pkg::s2ptc_lookup_req_t,
    parameter type          LOOKUP_ACK_TYPE                         = iommu_atd_cache_pkg::s2ptc_lookup_ack_t,
    parameter type          UPDATE_REQ_TYPE                         = iommu_atd_cache_pkg::s2ptc_update_req_t,
    parameter type          MTLB_TAG_TYPE                           = iommu_atd_cache_pkg::s2ptc_mtlb_tag_t,
    parameter type          MTLB_ITAG_TYPE                          = iommu_atd_cache_pkg::s2ptc_mtlb_itag_t,
    parameter type          MTLB_UTAG_TYPE                          = iommu_atd_cache_pkg::s2ptc_mtlb_utag_t,
    parameter type          MTLB_DAT_TYPE_NL                        = iommu_atd_cache_pkg::s2ptc_mtlb_dat_t_nl,
    parameter type          MTLB_DAT_TYPE_L                         = iommu_atd_cache_pkg::s2ptc_mtlb_dat_t_l,
    parameter type          MICROTLB_TAG_TYPE                       = iommu_atd_cache_pkg::s2ptc_microtlb_tag_t,
    parameter type          MICROTLB_INV_TAG_TYPE                   = iommu_atd_cache_pkg::s2ptc_microtlb_inv_tag_t,
    parameter type          MICROTLB_CONTENT_TYPE                   = iommu_atd_cache_pkg::s2ptc_microtlb_content_t,
    parameter   MICRO_TLB_IDX_WIDTH                                 = iommu_atd_cache_pkg::S2PTC_MICRO_TLB_IDX_WIDTH,
    parameter   CABIN_LKP_IDX_WIDTH                                 = iommu_atd_cache_pkg::S2PTC_CABIN_LKP_IDX_WIDTH,
    parameter   CABIN_UPD_IDX_WIDTH                                 = iommu_atd_cache_pkg::S2PTC_CABIN_UPD_IDX_WIDTH,
    parameter   CABIN_INV_IDX_WIDTH                                 = iommu_atd_cache_pkg::S2PTC_CABIN_INV_IDX_WIDTH,
    parameter   BANK_L0_IDX_WIDTH                                   = iommu_atd_cache_pkg::S2PTC_BANK_L0_IDX_WIDTH,
    parameter   BANK_L1_IDX_WIDTH                                   = iommu_atd_cache_pkg::S2PTC_BANK_L1_IDX_WIDTH,
    parameter   BANK_L2_IDX_WIDTH                                   = iommu_atd_cache_pkg::S2PTC_BANK_L2_IDX_WIDTH,
    parameter   BANK_L3_IDX_WIDTH                                   = iommu_atd_cache_pkg::S2PTC_BANK_L3_IDX_WIDTH,
    parameter   BANK_L4_IDX_WIDTH                                   = iommu_atd_cache_pkg::S2PTC_BANK_L4_IDX_WIDTH,
    parameter   BANK_L0_SET_IDX_WIDTH                               = iommu_atd_cache_pkg::S2PTC_BANK_L0_SET_IDX_WIDTH,
    parameter   BANK_L1_SET_IDX_WIDTH                               = iommu_atd_cache_pkg::S2PTC_BANK_L1_SET_IDX_WIDTH,
    parameter   BANK_L2_SET_IDX_WIDTH                               = iommu_atd_cache_pkg::S2PTC_BANK_L2_SET_IDX_WIDTH,
    parameter   BANK_L3_SET_IDX_WIDTH                               = iommu_atd_cache_pkg::S2PTC_BANK_L3_SET_IDX_WIDTH,
    parameter   BANK_L4_SET_IDX_WIDTH                               = iommu_atd_cache_pkg::S2PTC_BANK_L4_SET_IDX_WIDTH,
    parameter   BANK_L0_WAY_IDX_WIDTH                               = iommu_atd_cache_pkg::S2PTC_BANK_L0_WAY_IDX_WIDTH,
    parameter   BANK_L1_WAY_IDX_WIDTH                               = iommu_atd_cache_pkg::S2PTC_BANK_L1_WAY_IDX_WIDTH,
    parameter   BANK_L2_WAY_IDX_WIDTH                               = iommu_atd_cache_pkg::S2PTC_BANK_L2_WAY_IDX_WIDTH,
    parameter   BANK_L3_WAY_IDX_WIDTH                               = iommu_atd_cache_pkg::S2PTC_BANK_L3_WAY_IDX_WIDTH,
    parameter   BANK_L4_WAY_IDX_WIDTH                               = iommu_atd_cache_pkg::S2PTC_BANK_L4_WAY_IDX_WIDTH,
    parameter   CABIN_LKP_NUM                                       = 2**CABIN_LKP_IDX_WIDTH,
    parameter   CABIN_UPD_NUM                                       = 2**CABIN_UPD_IDX_WIDTH,
    parameter   CABIN_INV_NUM                                       = 2**CABIN_INV_IDX_WIDTH,
    parameter   BANK_L0_NUM                                         = 2**BANK_L0_IDX_WIDTH,
    parameter   BANK_L1_NUM                                         = 2**BANK_L1_IDX_WIDTH,
    parameter   BANK_L2_NUM                                         = 2**BANK_L2_IDX_WIDTH,
    parameter   BANK_L3_NUM                                         = 2**BANK_L3_IDX_WIDTH,
    parameter   BANK_L4_NUM                                         = 2**BANK_L4_IDX_WIDTH,
    parameter   BANK_L0_SET_NUM                                     = 2**BANK_L0_SET_IDX_WIDTH,
    parameter   BANK_L1_SET_NUM                                     = 2**BANK_L1_SET_IDX_WIDTH,
    parameter   BANK_L2_SET_NUM                                     = 2**BANK_L2_SET_IDX_WIDTH,
    parameter   BANK_L3_SET_NUM                                     = 2**BANK_L3_SET_IDX_WIDTH,
    parameter   BANK_L4_SET_NUM                                     = 2**BANK_L4_SET_IDX_WIDTH,
    parameter   BANK_L0_WAY_NUM                                     = 2**BANK_L0_WAY_IDX_WIDTH,
    parameter   BANK_L1_WAY_NUM                                     = 2**BANK_L1_WAY_IDX_WIDTH,
    parameter   BANK_L2_WAY_NUM                                     = 2**BANK_L2_WAY_IDX_WIDTH,
    parameter   BANK_L3_WAY_NUM                                     = 2**BANK_L3_WAY_IDX_WIDTH,
    parameter   BANK_L4_WAY_NUM                                     = 2**BANK_L4_WAY_IDX_WIDTH,
    parameter   BANK_L4_EMPTY                                       = 0,
    parameter   TECC_WIDTH                                          = 7,
    parameter   LDECC_WIDTH                                         = 6,
    parameter   NLDECC_WIDTH                                        = 6,
    parameter   SPARE_PARAM                                         = 0
)(
    input  logic                                                    clk,
    input  logic                                                    rstn,
    // LOOKUP
    input  logic                                                    lookup_req_valid_i,
    output logic                                                    lookup_req_ready_o,
    input  LOOKUP_REQ_TYPE                                          lookup_req_i,
    output logic                                                    lookup_ack_valid_o,
    output LOOKUP_ACK_TYPE                                          lookup_ack_o,
    // UPDATE
    input  logic                                                    update_req_valid_i,
    output logic                                                    update_req_ready_o,
    input  UPDATE_REQ_TYPE                                          update_req_i,
    output logic                                                    update_ack_valid_o,
    output UPDATE_REQ_TYPE                                          update_ack_o,
    // INV
    input  logic                                                    invalid_req_valid_i,
    output logic                                                    invalid_req_ready_o,
    input  INVALID_REQ_TYPE                                         invalid_req_i,
    output logic                                                    invalid_ack_valid_o,
    output INVALID_REQ_TYPE                                         invalid_ack_o,
    //
    output logic                                                    ram_initial_done_o,
    // CFG
    input  logic                                                    csr_fctl_gxl_i,
    input  logic                                                    multi_hit_check_i,
    output logic                                                    multi_hit_fault_o,
    output logic [1:0]                                              ecc_err_o,
    //
    input  logic                                                    spare_in
);
//=== Declare ===
    localparam  TRAM_DAT_WIDTH                                     = $bits(MTLB_TAG_TYPE)+TECC_WIDTH+1;
    localparam  IRAM_DAT_WIDTH                                     = $bits(MTLB_ITAG_TYPE)+TECC_WIDTH+1;
    localparam  LDRAM_DAT_WIDTH                                    = $bits(MTLB_DAT_TYPE_L)+LDECC_WIDTH+1;
    localparam  NLDRAM_DAT_WIDTH                                   = $bits(MTLB_DAT_TYPE_NL)+NLDECC_WIDTH+1;

    logic                                                                       ftlb_lookup_req_valid_i;
    logic                                                                       ftlb_lookup_req_ready_o;
    LOOKUP_REQ_TYPE                                                             ftlb_lookup_req_i;
    logic                                                                       ftlb_lookup_ack_valid_o;
    logic                                                                       ftlb_lookup_ack_ready_i;
    LOOKUP_ACK_TYPE                                                             ftlb_lookup_ack_o;
    logic                                                                       ftlb_update_req_valid_i;
    UPDATE_REQ_TYPE                                                             ftlb_update_req_i;
    logic                                                                       ftlb_mtlb_update_req_valid_i;
    logic                                                                       ftlb_mtlb_update_req_ready_o;
    UPDATE_REQ_TYPE                                                             ftlb_mtlb_update_req_i;
    logic                                                                       ftlb_inv_req_valid_i;
    INVALID_REQ_TYPE                                                            ftlb_inv_req_i;
    logic                                                                       ftlb_update_inv_ready_o;
    logic                                                                       ftlb_mtlb_lookup_req_valid_o;
    logic                                                                       ftlb_mtlb_lookup_req_ready_i;
    LOOKUP_REQ_TYPE                                                             ftlb_mtlb_lookup_req_o;
    logic                                                                       ftlb_mtlb_refill_req_valid_o;
    logic                                                                       ftlb_mtlb_refill_req_ready_i;
    UPDATE_REQ_TYPE                                                             ftlb_mtlb_refill_req_o;
    logic                                                                       ftlb_multi_hit_fault_o;
    logic                                                                       mtlb_lookup_req_valid_i;
    logic                                                                       mtlb_lookup_req_ready_o;
    LOOKUP_REQ_TYPE                                                             mtlb_lookup_req_i;
    logic                                                                       mtlb_update_req_valid_i;
    logic                                                                       mtlb_update_req_ready_o;
    UPDATE_REQ_TYPE                                                             mtlb_update_req_i;
    logic                                                                       mtlb_invalid_req_valid_i;
    logic                                                                       mtlb_invalid_req_ready_o;
    INVALID_REQ_TYPE                                                            mtlb_invalid_req_i;
    logic                                                                       mtlb_lookup_ack_valid_o;
    logic                                                                       mtlb_lookup_ack_ready_i;
    UPDATE_REQ_TYPE                                                             mtlb_lookup_ack_o;
    logic                                                                       mtlb_lookup_ack_hit_o;
    logic                                                                       mtlb_update_ack_valid_o;
    UPDATE_REQ_TYPE                                                             mtlb_update_ack_o;
    logic                                                                       mtlb_invalid_ack_valid_o;
    INVALID_REQ_TYPE                                                            mtlb_invalid_ack_o;
    logic                                                                       mtlb_invalid_req_valid_o;
    logic                                                                       mtlb_invalid_req_ready_i;
    INVALID_REQ_TYPE                                                            mtlb_invalid_req_o;

    logic [1:0]                                                                 mtlb_lookup_ack_valid_demux;
    logic [1:0]                                                                 mtlb_lookup_ack_ready_demux;

    logic [BANK_L0_NUM-1:0] [BANK_L0_WAY_NUM-1:0]                               mtlb_b00_tram_cs_o   ;
    logic [BANK_L0_NUM-1:0] [BANK_L0_WAY_NUM-1:0]                               mtlb_b00_tram_wr_o   ;
    logic [BANK_L0_NUM-1:0] [BANK_L0_WAY_NUM-1:0] [BANK_L0_SET_IDX_WIDTH-1:0]   mtlb_b00_tram_addr_o ;
    logic [BANK_L0_NUM-1:0] [BANK_L0_WAY_NUM-1:0] [TRAM_DAT_WIDTH-1:0]          mtlb_b00_tram_wdata_o;
    logic [BANK_L0_NUM-1:0] [BANK_L0_WAY_NUM-1:0] [TRAM_DAT_WIDTH-1:0]          mtlb_b00_tram_rdata_i;
    logic [BANK_L0_NUM-1:0] [BANK_L0_WAY_NUM-1:0]                               mtlb_b00_iram_cs_o   ;
    logic [BANK_L0_NUM-1:0] [BANK_L0_WAY_NUM-1:0]                               mtlb_b00_iram_wr_o   ;
    logic [BANK_L0_NUM-1:0] [BANK_L0_WAY_NUM-1:0] [BANK_L0_SET_IDX_WIDTH-1:0]   mtlb_b00_iram_addr_o ;
    logic [BANK_L0_NUM-1:0] [BANK_L0_WAY_NUM-1:0] [IRAM_DAT_WIDTH-1:0]          mtlb_b00_iram_wdata_o;
    logic [BANK_L0_NUM-1:0] [BANK_L0_WAY_NUM-1:0] [IRAM_DAT_WIDTH-1:0]          mtlb_b00_iram_rdata_i;
    logic [BANK_L0_NUM-1:0]                                                     mtlb_b00_uram_cs_o   ;
    logic [BANK_L0_NUM-1:0]                                                     mtlb_b00_uram_wr_o   ;
    logic [BANK_L0_NUM-1:0] [BANK_L0_SET_IDX_WIDTH-1:0]                         mtlb_b00_uram_addr_o ;
    MTLB_UTAG_TYPE [BANK_L0_NUM-1:0]                                            mtlb_b00_uram_wdata_o;
    MTLB_UTAG_TYPE [BANK_L0_NUM-1:0]                                            mtlb_b00_uram_rdata_i;
    logic [BANK_L0_NUM-1:0] [BANK_L0_WAY_NUM-1:0]                               mtlb_b00_dram_cs_o   ;
    logic [BANK_L0_NUM-1:0] [BANK_L0_WAY_NUM-1:0]                               mtlb_b00_dram_wr_o   ;
    logic [BANK_L0_NUM-1:0] [BANK_L0_WAY_NUM-1:0] [BANK_L0_SET_IDX_WIDTH-1:0]   mtlb_b00_dram_addr_o ;
    logic [BANK_L0_NUM-1:0] [BANK_L0_WAY_NUM-1:0] [LDRAM_DAT_WIDTH-1:0]         mtlb_b00_dram_wdata_o;
    logic [BANK_L0_NUM-1:0] [BANK_L0_WAY_NUM-1:0] [LDRAM_DAT_WIDTH-1:0]         mtlb_b00_dram_rdata_i;
    logic [BANK_L1_NUM-1:0] [BANK_L1_WAY_NUM-1:0]                               mtlb_b01_tram_cs_o   ;
    logic [BANK_L1_NUM-1:0] [BANK_L1_WAY_NUM-1:0]                               mtlb_b01_tram_wr_o   ;
    logic [BANK_L1_NUM-1:0] [BANK_L1_WAY_NUM-1:0] [BANK_L1_SET_IDX_WIDTH-1:0]   mtlb_b01_tram_addr_o ;
    logic [BANK_L1_NUM-1:0] [BANK_L1_WAY_NUM-1:0] [TRAM_DAT_WIDTH-1:0]          mtlb_b01_tram_wdata_o;
    logic [BANK_L1_NUM-1:0] [BANK_L1_WAY_NUM-1:0] [TRAM_DAT_WIDTH-1:0]          mtlb_b01_tram_rdata_i;
    logic [BANK_L1_NUM-1:0] [BANK_L1_WAY_NUM-1:0]                               mtlb_b01_iram_cs_o   ;
    logic [BANK_L1_NUM-1:0] [BANK_L1_WAY_NUM-1:0]                               mtlb_b01_iram_wr_o   ;
    logic [BANK_L1_NUM-1:0] [BANK_L1_WAY_NUM-1:0] [BANK_L1_SET_IDX_WIDTH-1:0]   mtlb_b01_iram_addr_o ;
    logic [BANK_L1_NUM-1:0] [BANK_L1_WAY_NUM-1:0] [IRAM_DAT_WIDTH-1:0]          mtlb_b01_iram_wdata_o;
    logic [BANK_L1_NUM-1:0] [BANK_L1_WAY_NUM-1:0] [IRAM_DAT_WIDTH-1:0]          mtlb_b01_iram_rdata_i;
    logic [BANK_L1_NUM-1:0]                                                     mtlb_b01_uram_cs_o   ;
    logic [BANK_L1_NUM-1:0]                                                     mtlb_b01_uram_wr_o   ;
    logic [BANK_L1_NUM-1:0] [BANK_L1_SET_IDX_WIDTH-1:0]                         mtlb_b01_uram_addr_o ;
    MTLB_UTAG_TYPE [BANK_L1_NUM-1:0]                                            mtlb_b01_uram_wdata_o;
    MTLB_UTAG_TYPE [BANK_L1_NUM-1:0]                                            mtlb_b01_uram_rdata_i;
    logic [BANK_L1_NUM-1:0] [BANK_L1_WAY_NUM-1:0]                               mtlb_b01_dram_cs_o   ;
    logic [BANK_L1_NUM-1:0] [BANK_L1_WAY_NUM-1:0]                               mtlb_b01_dram_wr_o   ;
    logic [BANK_L1_NUM-1:0] [BANK_L1_WAY_NUM-1:0] [BANK_L1_SET_IDX_WIDTH-1:0]   mtlb_b01_dram_addr_o ;
    logic [BANK_L1_NUM-1:0] [BANK_L1_WAY_NUM-1:0] [NLDRAM_DAT_WIDTH-1:0]        mtlb_b01_dram_wdata_o;
    logic [BANK_L1_NUM-1:0] [BANK_L1_WAY_NUM-1:0] [NLDRAM_DAT_WIDTH-1:0]        mtlb_b01_dram_rdata_i;
    logic [BANK_L2_NUM-1:0] [BANK_L2_WAY_NUM-1:0]                               mtlb_b10_tram_cs_o   ;
    logic [BANK_L2_NUM-1:0] [BANK_L2_WAY_NUM-1:0]                               mtlb_b10_tram_wr_o   ;
    logic [BANK_L2_NUM-1:0] [BANK_L2_WAY_NUM-1:0] [BANK_L2_SET_IDX_WIDTH-1:0]   mtlb_b10_tram_addr_o ;
    logic [BANK_L2_NUM-1:0] [BANK_L2_WAY_NUM-1:0] [TRAM_DAT_WIDTH-1:0]          mtlb_b10_tram_wdata_o;
    logic [BANK_L2_NUM-1:0] [BANK_L2_WAY_NUM-1:0] [TRAM_DAT_WIDTH-1:0]          mtlb_b10_tram_rdata_i;
    logic [BANK_L2_NUM-1:0] [BANK_L2_WAY_NUM-1:0]                               mtlb_b10_iram_cs_o   ;
    logic [BANK_L2_NUM-1:0] [BANK_L2_WAY_NUM-1:0]                               mtlb_b10_iram_wr_o   ;
    logic [BANK_L2_NUM-1:0] [BANK_L2_WAY_NUM-1:0] [BANK_L2_SET_IDX_WIDTH-1:0]   mtlb_b10_iram_addr_o ;
    logic [BANK_L2_NUM-1:0] [BANK_L2_WAY_NUM-1:0] [IRAM_DAT_WIDTH-1:0]          mtlb_b10_iram_wdata_o;
    logic [BANK_L2_NUM-1:0] [BANK_L2_WAY_NUM-1:0] [IRAM_DAT_WIDTH-1:0]          mtlb_b10_iram_rdata_i;
    logic [BANK_L2_NUM-1:0]                                                     mtlb_b10_uram_cs_o   ;
    logic [BANK_L2_NUM-1:0]                                                     mtlb_b10_uram_wr_o   ;
    logic [BANK_L2_NUM-1:0] [BANK_L2_SET_IDX_WIDTH-1:0]                         mtlb_b10_uram_addr_o ;
    MTLB_UTAG_TYPE [BANK_L2_NUM-1:0]                                            mtlb_b10_uram_wdata_o;
    MTLB_UTAG_TYPE [BANK_L2_NUM-1:0]                                            mtlb_b10_uram_rdata_i;
    logic [BANK_L2_NUM-1:0] [BANK_L2_WAY_NUM-1:0]                               mtlb_b10_dram_cs_o   ;
    logic [BANK_L2_NUM-1:0] [BANK_L2_WAY_NUM-1:0]                               mtlb_b10_dram_wr_o   ;
    logic [BANK_L2_NUM-1:0] [BANK_L2_WAY_NUM-1:0] [BANK_L2_SET_IDX_WIDTH-1:0]   mtlb_b10_dram_addr_o ;
    logic [BANK_L2_NUM-1:0] [BANK_L2_WAY_NUM-1:0] [NLDRAM_DAT_WIDTH-1:0]        mtlb_b10_dram_wdata_o;
    logic [BANK_L2_NUM-1:0] [BANK_L2_WAY_NUM-1:0] [NLDRAM_DAT_WIDTH-1:0]        mtlb_b10_dram_rdata_i;
    logic [BANK_L3_NUM-1:0] [BANK_L3_WAY_NUM-1:0]                               mtlb_b11_tram_cs_o   ;
    logic [BANK_L3_NUM-1:0] [BANK_L3_WAY_NUM-1:0]                               mtlb_b11_tram_wr_o   ;
    logic [BANK_L3_NUM-1:0] [BANK_L3_WAY_NUM-1:0] [BANK_L3_SET_IDX_WIDTH-1:0]   mtlb_b11_tram_addr_o ;
    logic [BANK_L3_NUM-1:0] [BANK_L3_WAY_NUM-1:0] [TRAM_DAT_WIDTH-1:0]          mtlb_b11_tram_wdata_o;
    logic [BANK_L3_NUM-1:0] [BANK_L3_WAY_NUM-1:0] [TRAM_DAT_WIDTH-1:0]          mtlb_b11_tram_rdata_i;
    logic [BANK_L3_NUM-1:0] [BANK_L3_WAY_NUM-1:0]                               mtlb_b11_iram_cs_o   ;
    logic [BANK_L3_NUM-1:0] [BANK_L3_WAY_NUM-1:0]                               mtlb_b11_iram_wr_o   ;
    logic [BANK_L3_NUM-1:0] [BANK_L3_WAY_NUM-1:0] [BANK_L3_SET_IDX_WIDTH-1:0]   mtlb_b11_iram_addr_o ;
    logic [BANK_L3_NUM-1:0] [BANK_L3_WAY_NUM-1:0] [IRAM_DAT_WIDTH-1:0]          mtlb_b11_iram_wdata_o;
    logic [BANK_L3_NUM-1:0] [BANK_L3_WAY_NUM-1:0] [IRAM_DAT_WIDTH-1:0]          mtlb_b11_iram_rdata_i;
    logic [BANK_L3_NUM-1:0]                                                     mtlb_b11_uram_cs_o   ;
    logic [BANK_L3_NUM-1:0]                                                     mtlb_b11_uram_wr_o   ;
    logic [BANK_L3_NUM-1:0] [BANK_L3_SET_IDX_WIDTH-1:0]                         mtlb_b11_uram_addr_o ;
    MTLB_UTAG_TYPE [BANK_L3_NUM-1:0]                                            mtlb_b11_uram_wdata_o;
    MTLB_UTAG_TYPE [BANK_L3_NUM-1:0]                                            mtlb_b11_uram_rdata_i;
    logic [BANK_L3_NUM-1:0] [BANK_L3_WAY_NUM-1:0]                               mtlb_b11_dram_cs_o   ;
    logic [BANK_L3_NUM-1:0] [BANK_L3_WAY_NUM-1:0]                               mtlb_b11_dram_wr_o   ;
    logic [BANK_L3_NUM-1:0] [BANK_L3_WAY_NUM-1:0] [BANK_L3_SET_IDX_WIDTH-1:0]   mtlb_b11_dram_addr_o ;
    logic [BANK_L3_NUM-1:0] [BANK_L3_WAY_NUM-1:0] [NLDRAM_DAT_WIDTH-1:0]        mtlb_b11_dram_wdata_o;
    logic [BANK_L3_NUM-1:0] [BANK_L3_WAY_NUM-1:0] [NLDRAM_DAT_WIDTH-1:0]        mtlb_b11_dram_rdata_i;
    logic [BANK_L4_NUM-1:0] [BANK_L4_WAY_NUM-1:0]                               mtlb_b04_tram_cs_o   ;
    logic [BANK_L4_NUM-1:0] [BANK_L4_WAY_NUM-1:0]                               mtlb_b04_tram_wr_o   ;
    logic [BANK_L4_NUM-1:0] [BANK_L4_WAY_NUM-1:0] [BANK_L4_SET_IDX_WIDTH-1:0]   mtlb_b04_tram_addr_o ;
    logic [BANK_L4_NUM-1:0] [BANK_L4_WAY_NUM-1:0] [TRAM_DAT_WIDTH-1:0]          mtlb_b04_tram_wdata_o;
    logic [BANK_L4_NUM-1:0] [BANK_L4_WAY_NUM-1:0] [TRAM_DAT_WIDTH-1:0]          mtlb_b04_tram_rdata_i;
    logic [BANK_L4_NUM-1:0] [BANK_L4_WAY_NUM-1:0]                               mtlb_b04_iram_cs_o   ;
    logic [BANK_L4_NUM-1:0] [BANK_L4_WAY_NUM-1:0]                               mtlb_b04_iram_wr_o   ;
    logic [BANK_L4_NUM-1:0] [BANK_L4_WAY_NUM-1:0] [BANK_L4_SET_IDX_WIDTH-1:0]   mtlb_b04_iram_addr_o ;
    logic [BANK_L4_NUM-1:0] [BANK_L4_WAY_NUM-1:0] [IRAM_DAT_WIDTH-1:0]          mtlb_b04_iram_wdata_o;
    logic [BANK_L4_NUM-1:0] [BANK_L4_WAY_NUM-1:0] [IRAM_DAT_WIDTH-1:0]          mtlb_b04_iram_rdata_i;
    logic [BANK_L4_NUM-1:0]                                                     mtlb_b04_uram_cs_o   ;
    logic [BANK_L4_NUM-1:0]                                                     mtlb_b04_uram_wr_o   ;
    logic [BANK_L4_NUM-1:0] [BANK_L4_SET_IDX_WIDTH-1:0]                         mtlb_b04_uram_addr_o ;
    MTLB_UTAG_TYPE [BANK_L4_NUM-1:0]                                            mtlb_b04_uram_wdata_o;
    MTLB_UTAG_TYPE [BANK_L4_NUM-1:0]                                            mtlb_b04_uram_rdata_i;
    logic [BANK_L4_NUM-1:0] [BANK_L4_WAY_NUM-1:0]                               mtlb_b04_dram_cs_o   ;
    logic [BANK_L4_NUM-1:0] [BANK_L4_WAY_NUM-1:0]                               mtlb_b04_dram_wr_o   ;
    logic [BANK_L4_NUM-1:0] [BANK_L4_WAY_NUM-1:0] [BANK_L4_SET_IDX_WIDTH-1:0]   mtlb_b04_dram_addr_o ;
    logic [BANK_L4_NUM-1:0] [BANK_L4_WAY_NUM-1:0] [NLDRAM_DAT_WIDTH-1:0]        mtlb_b04_dram_wdata_o;
    logic [BANK_L4_NUM-1:0] [BANK_L4_WAY_NUM-1:0] [NLDRAM_DAT_WIDTH-1:0]        mtlb_b04_dram_rdata_i;

    logic                                                                       ram_initial_done;

    logic [3:0]                                                                 mtlb_lookup_ack_o_pte_position;
    logic                                                                       mtlb_lookup_ack_o_is_leaf;

//=== Main Code ===
    assign ram_initial_done_o = ram_initial_done;

//=== ftlb2mtlb cont
    assign ftlb_lookup_ack_ready_i      = mtlb_lookup_ack_valid_o ? 1'b0 : 1'b1;

    acd_mtlb_ready_mux u0_mtlb_lookup_ack_demux(
    .clk                        (clk                        ),
    .rstn                       (rstn                       ),
    .valid_i                    (mtlb_lookup_ack_valid_o    ),
    .ready_o                    (mtlb_lookup_ack_ready_i    ),
    .valid_o                    (mtlb_lookup_ack_valid_demux),
    .ready_i                    (mtlb_lookup_ack_ready_demux)
    );
//    assign mtlb_lookup_ack_o_is_leaf    = mtlb_lookup_ack_o.PERM[2] | mtlb_lookup_ack_o.PERM[0];
    assign mtlb_lookup_ack_o_is_leaf    = mtlb_lookup_ack_o.lvl=='d0;
    assign ftlb_mtlb_update_req_valid_i = mtlb_lookup_ack_valid_demux[1] & mtlb_lookup_ack_hit_o & mtlb_lookup_ack_o_is_leaf;
    assign mtlb_lookup_ack_ready_demux[1]=ftlb_mtlb_update_req_valid_i ? ftlb_mtlb_update_req_ready_o : 1'b1;
    assign ftlb_mtlb_update_req_i       = mtlb_lookup_ack_o;

    assign ftlb_inv_req_valid_i         = mtlb_invalid_req_valid_o;
    assign mtlb_invalid_req_ready_i     = ftlb_update_inv_ready_o;
    assign ftlb_inv_req_i               = mtlb_invalid_req_o;

    assign mtlb_lookup_req_valid_i      = ftlb_mtlb_lookup_req_valid_o;
    assign ftlb_mtlb_lookup_req_ready_i = mtlb_lookup_req_ready_o;
    assign mtlb_lookup_req_i            = ftlb_mtlb_lookup_req_o;

    assign multi_hit_fault_o            = 'd0;

//=== lookup ack mux
generate
    if(CACHE_TYPE=='d0) begin
        assign mtlb_lookup_ack_o_pte_position = (mtlb_lookup_ack_o.lvl=='d4) ? {1'b0, mtlb_lookup_ack_o.addr[50:48]} :
                                                (mtlb_lookup_ack_o.lvl=='d3) ? {1'b0, mtlb_lookup_ack_o.addr[41:39]} :
                                                (mtlb_lookup_ack_o.lvl=='d2) ? {1'b0, mtlb_lookup_ack_o.addr[32:30]} :
                                                (mtlb_lookup_ack_o.lvl=='d1) ? (csr_fctl_gxl_i       ==1'b1 ? {1'b0, mtlb_lookup_ack_o.addr[24:22]} : {1'b0, mtlb_lookup_ack_o.addr[23:21]}) :
                                                (mtlb_lookup_ack_o.lvl=='d0) ? mtlb_lookup_ack_o.addr[15:12] : 4'b0;

        assign lookup_ack_valid_o           = mtlb_lookup_ack_valid_demux[0] ? 1'b1                                     : ftlb_lookup_ack_valid_o   ;
        assign lookup_ack_o.idx             = mtlb_lookup_ack_valid_demux[0] ? mtlb_lookup_ack_o.idx[TLB_QIDX_WIDTH-1-3:0]: ftlb_lookup_ack_o.idx     ;
        assign lookup_ack_o.lvl             = mtlb_lookup_ack_valid_demux[0] ? mtlb_lookup_ack_o.lvl                    : ftlb_lookup_ack_o.lvl     ;
        assign lookup_ack_o.hit             = mtlb_lookup_ack_valid_demux[0] ? mtlb_lookup_ack_hit_o                    : ftlb_lookup_ack_o.hit     ;
        assign lookup_ack_o.prefetched      = mtlb_lookup_ack_valid_demux[0] ? mtlb_lookup_ack_o.prefetched             : 1'b0                      ;
        assign lookup_ack_o.pte_position    = mtlb_lookup_ack_valid_demux[0] ? mtlb_lookup_ack_o_pte_position           : ftlb_lookup_ack_o.pte_position;
        assign lookup_ack_o.N               = mtlb_lookup_ack_valid_demux[0] ? mtlb_lookup_ack_o.N                      : ftlb_lookup_ack_o.N       ;
        assign lookup_ack_o.PBMT            = mtlb_lookup_ack_valid_demux[0] ? mtlb_lookup_ack_o.PBMT                   : ftlb_lookup_ack_o.PBMT    ;
        assign lookup_ack_o.D               = mtlb_lookup_ack_valid_demux[0] ? mtlb_lookup_ack_o.D                      : ftlb_lookup_ack_o.D       ;
        assign lookup_ack_o.A               = mtlb_lookup_ack_valid_demux[0] ? mtlb_lookup_ack_o.A                      : ftlb_lookup_ack_o.A       ;
        assign lookup_ack_o.PPN             = mtlb_lookup_ack_valid_demux[0] ? mtlb_lookup_ack_o.PPN                    : ftlb_lookup_ack_o.PPN     ;
        assign lookup_ack_o.PERM            = mtlb_lookup_ack_valid_demux[0] ? mtlb_lookup_ack_o.PERM                   : ftlb_lookup_ack_o.PERM    ;
        assign lookup_ack_o.V               = mtlb_lookup_ack_valid_demux[0] ? mtlb_lookup_ack_o.V                      : ftlb_lookup_ack_o.V       ;
        assign mtlb_lookup_ack_ready_demux[0]=1'b1;
    end
    else begin
        assign mtlb_lookup_ack_o_pte_position = (mtlb_lookup_ack_o.lvl=='d4) ? {1'b0, mtlb_lookup_ack_o.addr[50:48]} :
                                                (mtlb_lookup_ack_o.lvl=='d3) ? {1'b0, mtlb_lookup_ack_o.addr[41:39]} :
                                                (mtlb_lookup_ack_o.lvl=='d2) ? {1'b0, mtlb_lookup_ack_o.addr[32:30]} :
                                                (mtlb_lookup_ack_o.lvl=='d1) ? (mtlb_lookup_ack_o.sxl==1'b1 ? {1'b0, mtlb_lookup_ack_o.addr[24:22]} : {1'b0, mtlb_lookup_ack_o.addr[23:21]}) :
                                                (mtlb_lookup_ack_o.lvl=='d0) ? mtlb_lookup_ack_o.addr[15:12] : 4'b0;

        assign lookup_ack_valid_o           = mtlb_lookup_ack_valid_demux[0] ? 1'b1                                     : ftlb_lookup_ack_valid_o   ;
        assign lookup_ack_o.idx             = mtlb_lookup_ack_valid_demux[0] ? mtlb_lookup_ack_o.idx[TLB_QIDX_WIDTH-1-3:0]: ftlb_lookup_ack_o.idx     ;
        assign lookup_ack_o.lvl             = mtlb_lookup_ack_valid_demux[0] ? mtlb_lookup_ack_o.lvl                    : ftlb_lookup_ack_o.lvl     ;
        assign lookup_ack_o.hit             = mtlb_lookup_ack_valid_demux[0] ? mtlb_lookup_ack_hit_o                    : ftlb_lookup_ack_o.hit     ;
        assign lookup_ack_o.prefetched      = mtlb_lookup_ack_valid_demux[0] ? mtlb_lookup_ack_o.prefetched             : 1'b0                      ;
        assign lookup_ack_o.pte_position    = mtlb_lookup_ack_valid_demux[0] ? mtlb_lookup_ack_o_pte_position           : ftlb_lookup_ack_o.pte_position;
        assign lookup_ack_o.N               = mtlb_lookup_ack_valid_demux[0] ? mtlb_lookup_ack_o.N                      : ftlb_lookup_ack_o.N       ;
        assign lookup_ack_o.PBMT            = mtlb_lookup_ack_valid_demux[0] ? mtlb_lookup_ack_o.PBMT                   : ftlb_lookup_ack_o.PBMT    ;
        assign lookup_ack_o.D               = mtlb_lookup_ack_valid_demux[0] ? mtlb_lookup_ack_o.D                      : ftlb_lookup_ack_o.D       ;
        assign lookup_ack_o.A               = mtlb_lookup_ack_valid_demux[0] ? mtlb_lookup_ack_o.A                      : ftlb_lookup_ack_o.A       ;
        assign lookup_ack_o.PPN             = mtlb_lookup_ack_valid_demux[0] ? mtlb_lookup_ack_o.PPN                    : ftlb_lookup_ack_o.PPN     ;
        assign lookup_ack_o.PERM            = mtlb_lookup_ack_valid_demux[0] ? mtlb_lookup_ack_o.PERM                   : ftlb_lookup_ack_o.PERM    ;
        assign lookup_ack_o.V               = mtlb_lookup_ack_valid_demux[0] ? mtlb_lookup_ack_o.V                      : ftlb_lookup_ack_o.V       ;
        assign mtlb_lookup_ack_ready_demux[0]=1'b1;
    end
endgenerate

//=== update ack
    assign update_ack_valid_o = mtlb_update_ack_valid_o;
    assign update_ack_o       = mtlb_update_ack_o;

//=== invalid ack
    assign invalid_ack_valid_o = mtlb_invalid_ack_valid_o;
    assign invalid_ack_o       = mtlb_invalid_ack_o;

//=== microTLB inst ===
    assign ftlb_lookup_req_valid_i = lookup_req_valid_i & ram_initial_done;
    assign lookup_req_ready_o      = ftlb_lookup_req_ready_o & ram_initial_done;
    assign ftlb_lookup_req_i       = lookup_req_i;
    assign ftlb_update_req_valid_i = 1'b0;
    assign ftlb_update_req_i       = 'd0;

    iommu_atd_ptc_micro_tlb #(
    .CACHE_TYPE                             (CACHE_TYPE                     ), // = 0, 0:S2PTC, 1:S1PTC
    .TLB_QIDX_WIDTH                         (TLB_QIDX_WIDTH                 ), // = iommu_atd_cache_pkg::S2PTC_TLB_QIDX_WIDTH,
    .INVALID_REQ_TYPE                       (INVALID_REQ_TYPE               ), // = iommu_atd_cache_pkg::INVALID_REQ_TYPE,
    .MICRO_TLB_IDX_WIDTH                    (MICRO_TLB_IDX_WIDTH            ), // = iommu_atd_cache_pkg::S2PTC_MICRO_TLB_IDX_WIDTH,
    .LOOKUP_REQ_TYPE                        (LOOKUP_REQ_TYPE                ), // = iommu_acd_pkg::s2ptc_lookup_req_t,
    .LOOKUP_ACK_TYPE                        (LOOKUP_ACK_TYPE                ), // = iommu_acd_pkg::s2ptc_lookup_ack_t,
    .UPDATE_REQ_TYPE                        (UPDATE_REQ_TYPE                ), // = iommu_acd_pkg::s2ptc_update_req_t,
    .MICROTLB_TAG_TYPE                      (MICROTLB_TAG_TYPE              ), // = iommu_atd_cache_pkg::s2ptc_microtlb_tag_t,
    .MICROTLB_INV_TAG_TYPE                  (MICROTLB_INV_TAG_TYPE          ), // = iommu_atd_cache_pkg::s2ptc_microtlb_inv_tag_t,
    .MICROTLB_CONTENT_TYPE                  (MICROTLB_CONTENT_TYPE          ), // = iommu_atd_cache_pkg::s2ptc_microtlb_content_t,
    .SPARE_PARAM                            (1'b0                           )  // = 0
    ) u1_ftlb(
    .clk                                    (clk                            ),
    .rstn                                   (rstn                           ),
    .lookup_req_valid_i                     (ftlb_lookup_req_valid_i        ),
    .lookup_req_ready_o                     (ftlb_lookup_req_ready_o        ),
    .lookup_req_i                           (ftlb_lookup_req_i              ),
    .lookup_ack_valid_o                     (ftlb_lookup_ack_valid_o        ),
    .lookup_ack_ready_i                     (ftlb_lookup_ack_ready_i        ),
    .lookup_ack_o                           (ftlb_lookup_ack_o              ),
    .update_req_valid_i                     (ftlb_update_req_valid_i        ),
    .update_req_i                           (ftlb_update_req_i              ),
    .mtlb_update_req_valid_i                (ftlb_mtlb_update_req_valid_i   ),
    .mtlb_update_req_ready_o                (ftlb_mtlb_update_req_ready_o   ),
    .mtlb_update_req_i                      (ftlb_mtlb_update_req_i         ),
    .inv_req_valid_i                        (ftlb_inv_req_valid_i           ),
    .inv_req_i                              (ftlb_inv_req_i                 ),
    .update_inv_ready_o                     (ftlb_update_inv_ready_o        ),
    .mtlb_lookup_req_valid_o                (ftlb_mtlb_lookup_req_valid_o   ),
    .mtlb_lookup_req_ready_i                (ftlb_mtlb_lookup_req_ready_i   ),
    .mtlb_lookup_req_o                      (ftlb_mtlb_lookup_req_o         ),
    .mtlb_refill_req_valid_o                (ftlb_mtlb_refill_req_valid_o   ),
    .mtlb_refill_req_ready_i                (ftlb_mtlb_refill_req_ready_i   ),
    .mtlb_refill_req_o                      (ftlb_mtlb_refill_req_o         ),
    .csr_fctl_gxl_i                         (csr_fctl_gxl_i                 ),
    .multi_hit_check_i                      (multi_hit_check_i              ),
    .multi_hit_fault_o                      (ftlb_multi_hit_fault_o         ),
    .spare_i                                (1'b0                           )
);

//=== mainTLB inst ===
    assign mtlb_update_req_valid_i = update_req_valid_i & ram_initial_done;
    assign update_req_ready_o      = mtlb_update_req_ready_o & ram_initial_done;
    assign mtlb_update_req_i       = update_req_i;

    assign mtlb_invalid_req_valid_i= invalid_req_valid_i & ram_initial_done;
    assign invalid_req_ready_o     = mtlb_invalid_req_ready_o & ram_initial_done;
    assign mtlb_invalid_req_i      = invalid_req_i;

    iommu_atd_ptc_main_tlb #(
    .CACHE_TYPE                              (CACHE_TYPE                     ), // = 0, // 0:S2PTC, 1:S1PTC
    .INVALID_REQ_TYPE                        (INVALID_REQ_TYPE               ), // = iommu_atd_cache_pkg::INVALID_REQ_TYPE,
    .LOOKUP_REQ_TYPE                         (LOOKUP_REQ_TYPE                ), // = iommu_atd_cache_pkg::s2ptc_lookup_req_t,
    .LOOKUP_ACK_TYPE                         (LOOKUP_ACK_TYPE                ), // = iommu_atd_cache_pkg::s2ptc_lookup_ack_t,
    .UPDATE_REQ_TYPE                         (UPDATE_REQ_TYPE                ), // = iommu_atd_cache_pkg::s2ptc_update_req_t,
    .CABIN_LKP_IDX_WIDTH                     (CABIN_LKP_IDX_WIDTH            ), // = iommu_atd_cache_pkg::S2PTC_CABIN_LKP_IDX_WIDTH,
    .CABIN_UPD_IDX_WIDTH                     (CABIN_UPD_IDX_WIDTH            ), // = iommu_atd_cache_pkg::S2PTC_CABIN_UPD_IDX_WIDTH,
    .CABIN_INV_IDX_WIDTH                     (CABIN_INV_IDX_WIDTH            ), // = iommu_atd_cache_pkg::S2PTC_CABIN_INV_IDX_WIDTH,
    .BANK_L0_IDX_WIDTH                       (BANK_L0_IDX_WIDTH              ), // = iommu_atd_cache_pkg::S2PTC_BANK_L0_IDX_WIDTH,
    .BANK_L1_IDX_WIDTH                       (BANK_L1_IDX_WIDTH              ), // = iommu_atd_cache_pkg::S2PTC_BANK_L1_IDX_WIDTH,
    .BANK_L2_IDX_WIDTH                       (BANK_L2_IDX_WIDTH              ), // = iommu_atd_cache_pkg::S2PTC_BANK_L2_IDX_WIDTH,
    .BANK_L3_IDX_WIDTH                       (BANK_L3_IDX_WIDTH              ), // = iommu_atd_cache_pkg::S2PTC_BANK_L3_IDX_WIDTH,
    .BANK_L4_IDX_WIDTH                       (BANK_L4_IDX_WIDTH              ), // = iommu_atd_cache_pkg::S2PTC_BANK_L4_IDX_WIDTH,
    .BANK_L0_SET_IDX_WIDTH                   (BANK_L0_SET_IDX_WIDTH          ), // = iommu_atd_cache_pkg::S2PTC_BANK_L0_SET_IDX_WIDTH,
    .BANK_L1_SET_IDX_WIDTH                   (BANK_L1_SET_IDX_WIDTH          ), // = iommu_atd_cache_pkg::S2PTC_BANK_L1_SET_IDX_WIDTH,
    .BANK_L2_SET_IDX_WIDTH                   (BANK_L2_SET_IDX_WIDTH          ), // = iommu_atd_cache_pkg::S2PTC_BANK_L2_SET_IDX_WIDTH,
    .BANK_L3_SET_IDX_WIDTH                   (BANK_L3_SET_IDX_WIDTH          ), // = iommu_atd_cache_pkg::S2PTC_BANK_L3_SET_IDX_WIDTH,
    .BANK_L4_SET_IDX_WIDTH                   (BANK_L4_SET_IDX_WIDTH          ), // = iommu_atd_cache_pkg::S2PTC_BANK_L4_SET_IDX_WIDTH,
    .BANK_L0_WAY_IDX_WIDTH                   (BANK_L0_WAY_IDX_WIDTH          ), // = iommu_atd_cache_pkg::S2PTC_BANK_L0_WAY_IDX_WIDTH,
    .BANK_L1_WAY_IDX_WIDTH                   (BANK_L1_WAY_IDX_WIDTH          ), // = iommu_atd_cache_pkg::S2PTC_BANK_L1_WAY_IDX_WIDTH,
    .BANK_L2_WAY_IDX_WIDTH                   (BANK_L2_WAY_IDX_WIDTH          ), // = iommu_atd_cache_pkg::S2PTC_BANK_L2_WAY_IDX_WIDTH,
    .BANK_L3_WAY_IDX_WIDTH                   (BANK_L3_WAY_IDX_WIDTH          ), // = iommu_atd_cache_pkg::S2PTC_BANK_L3_WAY_IDX_WIDTH,
    .BANK_L4_WAY_IDX_WIDTH                   (BANK_L4_WAY_IDX_WIDTH          ), // = iommu_atd_cache_pkg::S2PTC_BANK_L4_WAY_IDX_WIDTH,
    .MTLB_TAG_TYPE                           (MTLB_TAG_TYPE                  ), // = iommu_atd_cache_pkg::s2ptc_mtlb_tag_t,
    .MTLB_ITAG_TYPE                          (MTLB_ITAG_TYPE                 ), // = iommu_atd_cache_pkg::s2ptc_mtlb_itag_t,
    .MTLB_UTAG_TYPE                          (MTLB_UTAG_TYPE                 ), // = iommu_atd_cache_pkg::s2ptc_mtlb_utag_t,
    .MTLB_DAT_TYPE                           (MTLB_DAT_TYPE_L                ), // = iommu_atd_cache_pkg::s2ptc_mtlb_dat_t_l,
    .MTLB_DAT_TYPE_NL                        (MTLB_DAT_TYPE_NL               ), // = iommu_atd_cache_pkg::s2ptc_mtlb_dat_t_nl,
    .BANK_L4_EMPTY                           (BANK_L4_EMPTY                  ), // = 0,
    .TECC_WIDTH                              (TECC_WIDTH                     ), // = 7,
    .LDECC_WIDTH                             (LDECC_WIDTH                    ), // = 6,
    .NLDECC_WIDTH                            (NLDECC_WIDTH                   ), // = 6,
    .SPARE_PARAM                             (1'b0                           )  // = 0
    ) u2_mtlb(
    .clk                                    (clk                            ),
    .rstn                                   (rstn                           ),
    .lookup_req_valid_i                     (mtlb_lookup_req_valid_i        ),
    .lookup_req_ready_o                     (mtlb_lookup_req_ready_o        ),
    .lookup_req_i                           (mtlb_lookup_req_i              ),
    .update_req_valid_i                     (mtlb_update_req_valid_i        ),
    .update_req_ready_o                     (mtlb_update_req_ready_o        ),
    .update_req_i                           (mtlb_update_req_i              ),
    .refill_req_valid_i                     (ftlb_mtlb_refill_req_valid_o   ),
    .refill_req_ready_o                     (ftlb_mtlb_refill_req_ready_i   ),
    .refill_req_i                           (ftlb_mtlb_refill_req_o         ),
    .invalid_req_valid_i                    (mtlb_invalid_req_valid_i       ),
    .invalid_req_ready_o                    (mtlb_invalid_req_ready_o       ),
    .invalid_req_i                          (mtlb_invalid_req_i             ),
    .lookup_ack_valid_o                     (mtlb_lookup_ack_valid_o        ),
    .lookup_ack_ready_i                     (mtlb_lookup_ack_ready_i        ),
    .lookup_ack_o                           (mtlb_lookup_ack_o              ),
    .lookup_ack_hit_o                       (mtlb_lookup_ack_hit_o          ),
    .update_ack_valid_o                     (mtlb_update_ack_valid_o        ),
    .update_ack_o                           (mtlb_update_ack_o              ),       // only idx used by now, other constant 0
    .invalid_ack_valid_o                    (mtlb_invalid_ack_valid_o       ),
    .invalid_ack_o                          (mtlb_invalid_ack_o             ),       // only idx used by now, other constant 0
    .invalid_req_valid_o                    (mtlb_invalid_req_valid_o       ),
    .invalid_req_ready_i                    (mtlb_invalid_req_ready_i       ),
    .invalid_req_o                          (mtlb_invalid_req_o             ),
    .b00_tram_cs_o                          (mtlb_b00_tram_cs_o                 ),
    .b00_tram_wr_o                          (mtlb_b00_tram_wr_o                 ),
    .b00_tram_addr_o                        (mtlb_b00_tram_addr_o               ),
    .b00_tram_wdata_o                       (mtlb_b00_tram_wdata_o              ),
    .b00_tram_rdata_i                       (mtlb_b00_tram_rdata_i              ),
    .b00_iram_cs_o                          (mtlb_b00_iram_cs_o                 ),
    .b00_iram_wr_o                          (mtlb_b00_iram_wr_o                 ),
    .b00_iram_addr_o                        (mtlb_b00_iram_addr_o               ),
    .b00_iram_wdata_o                       (mtlb_b00_iram_wdata_o              ),
    .b00_iram_rdata_i                       (mtlb_b00_iram_rdata_i              ),
    .b00_uram_cs_o                          (mtlb_b00_uram_cs_o                 ),
    .b00_uram_wr_o                          (mtlb_b00_uram_wr_o                 ),
    .b00_uram_addr_o                        (mtlb_b00_uram_addr_o               ),
    .b00_uram_wdata_o                       (mtlb_b00_uram_wdata_o              ),
    .b00_uram_rdata_i                       (mtlb_b00_uram_rdata_i              ),
    .b00_dram_cs_o                          (mtlb_b00_dram_cs_o                 ),
    .b00_dram_wr_o                          (mtlb_b00_dram_wr_o                 ),
    .b00_dram_addr_o                        (mtlb_b00_dram_addr_o               ),
    .b00_dram_wdata_o                       (mtlb_b00_dram_wdata_o              ),
    .b00_dram_rdata_i                       (mtlb_b00_dram_rdata_i              ),
    .b01_tram_cs_o                          (mtlb_b01_tram_cs_o                 ),
    .b01_tram_wr_o                          (mtlb_b01_tram_wr_o                 ),
    .b01_tram_addr_o                        (mtlb_b01_tram_addr_o               ),
    .b01_tram_wdata_o                       (mtlb_b01_tram_wdata_o              ),
    .b01_tram_rdata_i                       (mtlb_b01_tram_rdata_i              ),
    .b01_iram_cs_o                          (mtlb_b01_iram_cs_o                 ),
    .b01_iram_wr_o                          (mtlb_b01_iram_wr_o                 ),
    .b01_iram_addr_o                        (mtlb_b01_iram_addr_o               ),
    .b01_iram_wdata_o                       (mtlb_b01_iram_wdata_o              ),
    .b01_iram_rdata_i                       (mtlb_b01_iram_rdata_i              ),
    .b01_uram_cs_o                          (mtlb_b01_uram_cs_o                 ),
    .b01_uram_wr_o                          (mtlb_b01_uram_wr_o                 ),
    .b01_uram_addr_o                        (mtlb_b01_uram_addr_o               ),
    .b01_uram_wdata_o                       (mtlb_b01_uram_wdata_o              ),
    .b01_uram_rdata_i                       (mtlb_b01_uram_rdata_i              ),
    .b01_dram_cs_o                          (mtlb_b01_dram_cs_o                 ),
    .b01_dram_wr_o                          (mtlb_b01_dram_wr_o                 ),
    .b01_dram_addr_o                        (mtlb_b01_dram_addr_o               ),
    .b01_dram_wdata_o                       (mtlb_b01_dram_wdata_o              ),
    .b01_dram_rdata_i                       (mtlb_b01_dram_rdata_i              ),
    .b10_tram_cs_o                          (mtlb_b10_tram_cs_o                 ),
    .b10_tram_wr_o                          (mtlb_b10_tram_wr_o                 ),
    .b10_tram_addr_o                        (mtlb_b10_tram_addr_o               ),
    .b10_tram_wdata_o                       (mtlb_b10_tram_wdata_o              ),
    .b10_tram_rdata_i                       (mtlb_b10_tram_rdata_i              ),
    .b10_iram_cs_o                          (mtlb_b10_iram_cs_o                 ),
    .b10_iram_wr_o                          (mtlb_b10_iram_wr_o                 ),
    .b10_iram_addr_o                        (mtlb_b10_iram_addr_o               ),
    .b10_iram_wdata_o                       (mtlb_b10_iram_wdata_o              ),
    .b10_iram_rdata_i                       (mtlb_b10_iram_rdata_i              ),
    .b10_uram_cs_o                          (mtlb_b10_uram_cs_o                 ),
    .b10_uram_wr_o                          (mtlb_b10_uram_wr_o                 ),
    .b10_uram_addr_o                        (mtlb_b10_uram_addr_o               ),
    .b10_uram_wdata_o                       (mtlb_b10_uram_wdata_o              ),
    .b10_uram_rdata_i                       (mtlb_b10_uram_rdata_i              ),
    .b10_dram_cs_o                          (mtlb_b10_dram_cs_o                 ),
    .b10_dram_wr_o                          (mtlb_b10_dram_wr_o                 ),
    .b10_dram_addr_o                        (mtlb_b10_dram_addr_o               ),
    .b10_dram_wdata_o                       (mtlb_b10_dram_wdata_o              ),
    .b10_dram_rdata_i                       (mtlb_b10_dram_rdata_i              ),
    .b11_tram_cs_o                          (mtlb_b11_tram_cs_o                 ),
    .b11_tram_wr_o                          (mtlb_b11_tram_wr_o                 ),
    .b11_tram_addr_o                        (mtlb_b11_tram_addr_o               ),
    .b11_tram_wdata_o                       (mtlb_b11_tram_wdata_o              ),
    .b11_tram_rdata_i                       (mtlb_b11_tram_rdata_i              ),
    .b11_iram_cs_o                          (mtlb_b11_iram_cs_o                 ),
    .b11_iram_wr_o                          (mtlb_b11_iram_wr_o                 ),
    .b11_iram_addr_o                        (mtlb_b11_iram_addr_o               ),
    .b11_iram_wdata_o                       (mtlb_b11_iram_wdata_o              ),
    .b11_iram_rdata_i                       (mtlb_b11_iram_rdata_i              ),
    .b11_uram_cs_o                          (mtlb_b11_uram_cs_o                 ),
    .b11_uram_wr_o                          (mtlb_b11_uram_wr_o                 ),
    .b11_uram_addr_o                        (mtlb_b11_uram_addr_o               ),
    .b11_uram_wdata_o                       (mtlb_b11_uram_wdata_o              ),
    .b11_uram_rdata_i                       (mtlb_b11_uram_rdata_i              ),
    .b11_dram_cs_o                          (mtlb_b11_dram_cs_o                 ),
    .b11_dram_wr_o                          (mtlb_b11_dram_wr_o                 ),
    .b11_dram_addr_o                        (mtlb_b11_dram_addr_o               ),
    .b11_dram_wdata_o                       (mtlb_b11_dram_wdata_o              ),
    .b11_dram_rdata_i                       (mtlb_b11_dram_rdata_i              ),
    .b04_tram_cs_o                          (mtlb_b04_tram_cs_o                 ),
    .b04_tram_wr_o                          (mtlb_b04_tram_wr_o                 ),
    .b04_tram_addr_o                        (mtlb_b04_tram_addr_o               ),
    .b04_tram_wdata_o                       (mtlb_b04_tram_wdata_o              ),
    .b04_tram_rdata_i                       (mtlb_b04_tram_rdata_i              ),
    .b04_iram_cs_o                          (mtlb_b04_iram_cs_o                 ),
    .b04_iram_wr_o                          (mtlb_b04_iram_wr_o                 ),
    .b04_iram_addr_o                        (mtlb_b04_iram_addr_o               ),
    .b04_iram_wdata_o                       (mtlb_b04_iram_wdata_o              ),
    .b04_iram_rdata_i                       (mtlb_b04_iram_rdata_i              ),
    .b04_uram_cs_o                          (mtlb_b04_uram_cs_o                 ),
    .b04_uram_wr_o                          (mtlb_b04_uram_wr_o                 ),
    .b04_uram_addr_o                        (mtlb_b04_uram_addr_o               ),
    .b04_uram_wdata_o                       (mtlb_b04_uram_wdata_o              ),
    .b04_uram_rdata_i                       (mtlb_b04_uram_rdata_i              ),
    .b04_dram_cs_o                          (mtlb_b04_dram_cs_o                 ),
    .b04_dram_wr_o                          (mtlb_b04_dram_wr_o                 ),
    .b04_dram_addr_o                        (mtlb_b04_dram_addr_o               ),
    .b04_dram_wdata_o                       (mtlb_b04_dram_wdata_o              ),
    .b04_dram_rdata_i                       (mtlb_b04_dram_rdata_i              ),
    .csr_fctl_gxl_i                         (csr_fctl_gxl_i                 ),
    .multi_hit_check_i                      (multi_hit_check_i              ),
    .multi_hit_fault_o                      (                               ),
    .ecc_err_o                              (ecc_err_o                          ),
    .spare_in                               (1'b0                           )
    );

//=== MTLB RAM inst
    iommu_atd_s2ptc_mtlb_ram_wrap #(
    .BANK_L0_IDX_WIDTH                      (BANK_L0_IDX_WIDTH              ), // = iommu_atd_cache_pkg::S2PTC_BANK_L0_IDX_WIDTH,
    .BANK_L1_IDX_WIDTH                      (BANK_L1_IDX_WIDTH              ), // = iommu_atd_cache_pkg::S2PTC_BANK_L1_IDX_WIDTH,
    .BANK_L2_IDX_WIDTH                      (BANK_L2_IDX_WIDTH              ), // = iommu_atd_cache_pkg::S2PTC_BANK_L2_IDX_WIDTH,
    .BANK_L3_IDX_WIDTH                      (BANK_L3_IDX_WIDTH              ), // = iommu_atd_cache_pkg::S2PTC_BANK_L2_IDX_WIDTH,
    .BANK_L4_IDX_WIDTH                      (BANK_L4_IDX_WIDTH              ), // = iommu_atd_cache_pkg::S2PTC_BANK_L2_IDX_WIDTH,
    .BANK_L0_SET_IDX_WIDTH                  (BANK_L0_SET_IDX_WIDTH          ), // = iommu_atd_cache_pkg::S2PTC_BANK_L0_SET_IDX_WIDTH,
    .BANK_L1_SET_IDX_WIDTH                  (BANK_L1_SET_IDX_WIDTH          ), // = iommu_atd_cache_pkg::S2PTC_BANK_L1_SET_IDX_WIDTH,
    .BANK_L2_SET_IDX_WIDTH                  (BANK_L2_SET_IDX_WIDTH          ), // = iommu_atd_cache_pkg::S2PTC_BANK_L2_SET_IDX_WIDTH,
    .BANK_L3_SET_IDX_WIDTH                  (BANK_L3_SET_IDX_WIDTH          ), // = iommu_atd_cache_pkg::S2PTC_BANK_L2_SET_IDX_WIDTH,
    .BANK_L4_SET_IDX_WIDTH                  (BANK_L4_SET_IDX_WIDTH          ), // = iommu_atd_cache_pkg::S2PTC_BANK_L2_SET_IDX_WIDTH,
    .BANK_L0_WAY_IDX_WIDTH                  (BANK_L0_WAY_IDX_WIDTH          ), // = iommu_atd_cache_pkg::S2PTC_BANK_L0_WAY_IDX_WIDTH,
    .BANK_L1_WAY_IDX_WIDTH                  (BANK_L1_WAY_IDX_WIDTH          ), // = iommu_atd_cache_pkg::S2PTC_BANK_L1_WAY_IDX_WIDTH,
    .BANK_L2_WAY_IDX_WIDTH                  (BANK_L2_WAY_IDX_WIDTH          ), // = iommu_atd_cache_pkg::S2PTC_BANK_L2_WAY_IDX_WIDTH,
    .BANK_L3_WAY_IDX_WIDTH                  (BANK_L3_WAY_IDX_WIDTH          ), // = iommu_atd_cache_pkg::S2PTC_BANK_L2_WAY_IDX_WIDTH,
    .BANK_L4_WAY_IDX_WIDTH                  (BANK_L4_WAY_IDX_WIDTH          ), // = iommu_atd_cache_pkg::S2PTC_BANK_L2_WAY_IDX_WIDTH,
    .MTLB_TAG_TYPE                          (MTLB_TAG_TYPE                  ), // = iommu_atd_cache_pkg::s2ptc_mtlb_tag_t,
    .MTLB_ITAG_TYPE                         (MTLB_ITAG_TYPE                 ), // = iommu_atd_cache_pkg::s2ptc_mtlb_itag_t,
    .MTLB_UTAG_TYPE                         (MTLB_UTAG_TYPE                 ), // = iommu_atd_cache_pkg::s2ptc_mtlb_utag_t,
    .MTLB_DAT_TYPE                          (MTLB_DAT_TYPE_L                ), // = iommu_atd_cache_pkg::s2ptc_mtlb_dat_t_l,
    .MTLB_DAT_TYPE_NL                       (MTLB_DAT_TYPE_NL               ), // = iommu_atd_cache_pkg::s2ptc_mtlb_dat_t_nl,
    .BANK_L4_EMPTY                          (BANK_L4_EMPTY                  ), // = 0,
    .TECC_WIDTH                             (TECC_WIDTH                     ), // = 7,
    .LDECC_WIDTH                            (LDECC_WIDTH                    ), // = 6,
    .NLDECC_WIDTH                           (NLDECC_WIDTH                   ), // = 6,
    .SPARE_PARAM                            (1'b0                           )  // = 0
    ) u3_mtlb_ram(
    .clk                                    (clk                    ),
    .rstn                                   (rstn                   ),
    .ram_initial_done_o                     (ram_initial_done       ),
    .b00_tram_cs_i                          (mtlb_b00_tram_cs_o     ),
    .b00_tram_wr_i                          (mtlb_b00_tram_wr_o     ),
    .b00_tram_addr_i                        (mtlb_b00_tram_addr_o   ),
    .b00_tram_wdata_i                       (mtlb_b00_tram_wdata_o  ),
    .b00_tram_rdata_o                       (mtlb_b00_tram_rdata_i  ),
    .b00_iram_cs_i                          (mtlb_b00_iram_cs_o     ),
    .b00_iram_wr_i                          (mtlb_b00_iram_wr_o     ),
    .b00_iram_addr_i                        (mtlb_b00_iram_addr_o   ),
    .b00_iram_wdata_i                       (mtlb_b00_iram_wdata_o  ),
    .b00_iram_rdata_o                       (mtlb_b00_iram_rdata_i  ),
    .b00_uram_cs_i                          (mtlb_b00_uram_cs_o     ),
    .b00_uram_wr_i                          (mtlb_b00_uram_wr_o     ),
    .b00_uram_addr_i                        (mtlb_b00_uram_addr_o   ),
    .b00_uram_wdata_i                       (mtlb_b00_uram_wdata_o  ),
    .b00_uram_rdata_o                       (mtlb_b00_uram_rdata_i  ),
    .b00_dram_cs_i                          (mtlb_b00_dram_cs_o     ),
    .b00_dram_wr_i                          (mtlb_b00_dram_wr_o     ),
    .b00_dram_addr_i                        (mtlb_b00_dram_addr_o   ),
    .b00_dram_wdata_i                       (mtlb_b00_dram_wdata_o  ),
    .b00_dram_rdata_o                       (mtlb_b00_dram_rdata_i  ),
    .b01_tram_cs_i                          (mtlb_b01_tram_cs_o     ),
    .b01_tram_wr_i                          (mtlb_b01_tram_wr_o     ),
    .b01_tram_addr_i                        (mtlb_b01_tram_addr_o   ),
    .b01_tram_wdata_i                       (mtlb_b01_tram_wdata_o  ),
    .b01_tram_rdata_o                       (mtlb_b01_tram_rdata_i  ),
    .b01_iram_cs_i                          (mtlb_b01_iram_cs_o     ),
    .b01_iram_wr_i                          (mtlb_b01_iram_wr_o     ),
    .b01_iram_addr_i                        (mtlb_b01_iram_addr_o   ),
    .b01_iram_wdata_i                       (mtlb_b01_iram_wdata_o  ),
    .b01_iram_rdata_o                       (mtlb_b01_iram_rdata_i  ),
    .b01_uram_cs_i                          (mtlb_b01_uram_cs_o     ),
    .b01_uram_wr_i                          (mtlb_b01_uram_wr_o     ),
    .b01_uram_addr_i                        (mtlb_b01_uram_addr_o   ),
    .b01_uram_wdata_i                       (mtlb_b01_uram_wdata_o  ),
    .b01_uram_rdata_o                       (mtlb_b01_uram_rdata_i  ),
    .b01_dram_cs_i                          (mtlb_b01_dram_cs_o     ),
    .b01_dram_wr_i                          (mtlb_b01_dram_wr_o     ),
    .b01_dram_addr_i                        (mtlb_b01_dram_addr_o   ),
    .b01_dram_wdata_i                       (mtlb_b01_dram_wdata_o  ),
    .b01_dram_rdata_o                       (mtlb_b01_dram_rdata_i  ),
    .b10_tram_cs_i                          (mtlb_b10_tram_cs_o     ),
    .b10_tram_wr_i                          (mtlb_b10_tram_wr_o     ),
    .b10_tram_addr_i                        (mtlb_b10_tram_addr_o   ),
    .b10_tram_wdata_i                       (mtlb_b10_tram_wdata_o  ),
    .b10_tram_rdata_o                       (mtlb_b10_tram_rdata_i  ),
    .b10_iram_cs_i                          (mtlb_b10_iram_cs_o     ),
    .b10_iram_wr_i                          (mtlb_b10_iram_wr_o     ),
    .b10_iram_addr_i                        (mtlb_b10_iram_addr_o   ),
    .b10_iram_wdata_i                       (mtlb_b10_iram_wdata_o  ),
    .b10_iram_rdata_o                       (mtlb_b10_iram_rdata_i  ),
    .b10_uram_cs_i                          (mtlb_b10_uram_cs_o     ),
    .b10_uram_wr_i                          (mtlb_b10_uram_wr_o     ),
    .b10_uram_addr_i                        (mtlb_b10_uram_addr_o   ),
    .b10_uram_wdata_i                       (mtlb_b10_uram_wdata_o  ),
    .b10_uram_rdata_o                       (mtlb_b10_uram_rdata_i  ),
    .b10_dram_cs_i                          (mtlb_b10_dram_cs_o     ),
    .b10_dram_wr_i                          (mtlb_b10_dram_wr_o     ),
    .b10_dram_addr_i                        (mtlb_b10_dram_addr_o   ),
    .b10_dram_wdata_i                       (mtlb_b10_dram_wdata_o  ),
    .b10_dram_rdata_o                       (mtlb_b10_dram_rdata_i  ),
    .b11_tram_cs_i                          (mtlb_b11_tram_cs_o     ),
    .b11_tram_wr_i                          (mtlb_b11_tram_wr_o     ),
    .b11_tram_addr_i                        (mtlb_b11_tram_addr_o   ),
    .b11_tram_wdata_i                       (mtlb_b11_tram_wdata_o  ),
    .b11_tram_rdata_o                       (mtlb_b11_tram_rdata_i  ),
    .b11_iram_cs_i                          (mtlb_b11_iram_cs_o     ),
    .b11_iram_wr_i                          (mtlb_b11_iram_wr_o     ),
    .b11_iram_addr_i                        (mtlb_b11_iram_addr_o   ),
    .b11_iram_wdata_i                       (mtlb_b11_iram_wdata_o  ),
    .b11_iram_rdata_o                       (mtlb_b11_iram_rdata_i  ),
    .b11_uram_cs_i                          (mtlb_b11_uram_cs_o     ),
    .b11_uram_wr_i                          (mtlb_b11_uram_wr_o     ),
    .b11_uram_addr_i                        (mtlb_b11_uram_addr_o   ),
    .b11_uram_wdata_i                       (mtlb_b11_uram_wdata_o  ),
    .b11_uram_rdata_o                       (mtlb_b11_uram_rdata_i  ),
    .b11_dram_cs_i                          (mtlb_b11_dram_cs_o     ),
    .b11_dram_wr_i                          (mtlb_b11_dram_wr_o     ),
    .b11_dram_addr_i                        (mtlb_b11_dram_addr_o   ),
    .b11_dram_wdata_i                       (mtlb_b11_dram_wdata_o  ),
    .b11_dram_rdata_o                       (mtlb_b11_dram_rdata_i  ),
    .b04_tram_cs_i                          (mtlb_b04_tram_cs_o     ),
    .b04_tram_wr_i                          (mtlb_b04_tram_wr_o     ),
    .b04_tram_addr_i                        (mtlb_b04_tram_addr_o   ),
    .b04_tram_wdata_i                       (mtlb_b04_tram_wdata_o  ),
    .b04_tram_rdata_o                       (mtlb_b04_tram_rdata_i  ),
    .b04_iram_cs_i                          (mtlb_b04_iram_cs_o     ),
    .b04_iram_wr_i                          (mtlb_b04_iram_wr_o     ),
    .b04_iram_addr_i                        (mtlb_b04_iram_addr_o   ),
    .b04_iram_wdata_i                       (mtlb_b04_iram_wdata_o  ),
    .b04_iram_rdata_o                       (mtlb_b04_iram_rdata_i  ),
    .b04_uram_cs_i                          (mtlb_b04_uram_cs_o     ),
    .b04_uram_wr_i                          (mtlb_b04_uram_wr_o     ),
    .b04_uram_addr_i                        (mtlb_b04_uram_addr_o   ),
    .b04_uram_wdata_i                       (mtlb_b04_uram_wdata_o  ),
    .b04_uram_rdata_o                       (mtlb_b04_uram_rdata_i  ),
    .b04_dram_cs_i                          (mtlb_b04_dram_cs_o     ),
    .b04_dram_wr_i                          (mtlb_b04_dram_wr_o     ),
    .b04_dram_addr_i                        (mtlb_b04_dram_addr_o   ),
    .b04_dram_wdata_i                       (mtlb_b04_dram_wdata_o  ),
    .b04_dram_rdata_o                       (mtlb_b04_dram_rdata_i  ),
    .spare_in                               (1'b0                   )
    );

endmodule
