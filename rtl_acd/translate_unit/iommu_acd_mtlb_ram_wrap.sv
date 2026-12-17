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

module iommu_acd_mtlb_ram_wrap #(
    parameter   BANK_4K_IDX_WIDTH                                           = iommu_acd_pkg::BANK_4K_IDX_WIDTH,
    parameter   BANK_2M_IDX_WIDTH                                           = iommu_acd_pkg::BANK_2M_IDX_WIDTH,
    parameter   BANK_1G_IDX_WIDTH                                           = iommu_acd_pkg::BANK_1G_IDX_WIDTH,
    parameter   BANK_0T_IDX_WIDTH                                           = iommu_acd_pkg::BANK_0T_IDX_WIDTH,
    parameter   BANK_4K_SET_IDX_WIDTH                                       = iommu_acd_pkg::BANK_4K_SET_IDX_WIDTH,
    parameter   BANK_2M_SET_IDX_WIDTH                                       = iommu_acd_pkg::BANK_2M_SET_IDX_WIDTH,
    parameter   BANK_1G_SET_IDX_WIDTH                                       = iommu_acd_pkg::BANK_1G_SET_IDX_WIDTH,
    parameter   BANK_0T_SET_IDX_WIDTH                                       = iommu_acd_pkg::BANK_0T_SET_IDX_WIDTH,
    parameter   BANK_4K_WAY_IDX_WIDTH                                       = iommu_acd_pkg::BANK_4K_WAY_IDX_WIDTH,
    parameter   BANK_2M_WAY_IDX_WIDTH                                       = iommu_acd_pkg::BANK_2M_WAY_IDX_WIDTH,
    parameter   BANK_1G_WAY_IDX_WIDTH                                       = iommu_acd_pkg::BANK_1G_WAY_IDX_WIDTH,
    parameter   BANK_0T_WAY_IDX_WIDTH                                       = iommu_acd_pkg::BANK_0T_WAY_IDX_WIDTH,
    parameter   BANK_4K_NUM                                                 = 2**BANK_4K_IDX_WIDTH,
    parameter   BANK_2M_NUM                                                 = 2**BANK_2M_IDX_WIDTH,
    parameter   BANK_1G_NUM                                                 = 2**BANK_1G_IDX_WIDTH,
    parameter   BANK_0T_NUM                                                 = 2**BANK_0T_IDX_WIDTH,
    parameter   BANK_4K_SET_NUM                                             = 2**BANK_4K_SET_IDX_WIDTH,
    parameter   BANK_2M_SET_NUM                                             = 2**BANK_2M_SET_IDX_WIDTH,
    parameter   BANK_1G_SET_NUM                                             = 2**BANK_1G_SET_IDX_WIDTH,
    parameter   BANK_0T_SET_NUM                                             = 2**BANK_0T_SET_IDX_WIDTH,
    parameter   BANK_4K_WAY_NUM                                             = 2**BANK_4K_WAY_IDX_WIDTH,
    parameter   BANK_2M_WAY_NUM                                             = 2**BANK_2M_WAY_IDX_WIDTH,
    parameter   BANK_1G_WAY_NUM                                             = 2**BANK_1G_WAY_IDX_WIDTH,
    parameter   BANK_0T_WAY_NUM                                             = 2**BANK_0T_WAY_IDX_WIDTH,
    parameter type          MTLB_TAG_TYPE                                               = iommu_acd_pkg::mtlb_tag_t,
    parameter type          MTLB_ITAG_TYPE                                              = iommu_acd_pkg::mtlb_itag_t,
    parameter type          MTLB_UTAG_TYPE                                              = iommu_acd_pkg::mtlb_utag_t,
    parameter type          MTLB_DAT_TYPE                                               = iommu_acd_pkg::mtlb_dat_t,
    parameter   ECC_WIDTH                                                   = 7,
    parameter   TRAM_DAT_WIDTH                                              = $bits(MTLB_TAG_TYPE)+ECC_WIDTH+1,
    parameter   IRAM_DAT_WIDTH                                              = $bits(MTLB_ITAG_TYPE)+ECC_WIDTH+1,
    parameter   DRAM_DAT_WIDTH                                              = $bits(MTLB_DAT_TYPE)+ECC_WIDTH+1,
    parameter   SPARE_PARAM                                                 = 0
)(
    input  logic                                                                        clk,
    input  logic                                                                        rstn,
    // RAM                                                                              
    output logic                                                                        ram_initial_done_o,

    input  logic [BANK_4K_NUM-1:0] [BANK_4K_WAY_NUM-1:0]                                b00_tram_cs_i,
    input  logic [BANK_4K_NUM-1:0] [BANK_4K_WAY_NUM-1:0]                                b00_tram_wr_i,
    input  logic [BANK_4K_NUM-1:0] [BANK_4K_WAY_NUM-1:0] [BANK_4K_SET_IDX_WIDTH-1:0]    b00_tram_addr_i,
    input  logic [BANK_4K_NUM-1:0]  [BANK_4K_WAY_NUM-1:0] [TRAM_DAT_WIDTH-1:0]          b00_tram_wdata_i,
    output logic [BANK_4K_NUM-1:0]  [BANK_4K_WAY_NUM-1:0] [TRAM_DAT_WIDTH-1:0]          b00_tram_rdata_o,
    input  logic [BANK_4K_NUM-1:0] [BANK_4K_WAY_NUM-1:0]                                b00_iram_cs_i,
    input  logic [BANK_4K_NUM-1:0] [BANK_4K_WAY_NUM-1:0]                                b00_iram_wr_i,
    input  logic [BANK_4K_NUM-1:0] [BANK_4K_WAY_NUM-1:0] [BANK_4K_SET_IDX_WIDTH-1:0]    b00_iram_addr_i,
    input  logic [BANK_4K_NUM-1:0] [BANK_4K_WAY_NUM-1:0] [IRAM_DAT_WIDTH-1:0]           b00_iram_wdata_i,
    output logic [BANK_4K_NUM-1:0] [BANK_4K_WAY_NUM-1:0] [IRAM_DAT_WIDTH-1:0]           b00_iram_rdata_o,
    input  logic [BANK_4K_NUM-1:0]                                                      b00_uram_cs_i,
    input  logic [BANK_4K_NUM-1:0]                                                      b00_uram_wr_i,
    input  logic [BANK_4K_NUM-1:0] [BANK_4K_SET_IDX_WIDTH-1:0]                          b00_uram_addr_i,
    input  MTLB_UTAG_TYPE [BANK_4K_NUM-1:0]                                             b00_uram_wdata_i,
    output MTLB_UTAG_TYPE [BANK_4K_NUM-1:0]                                             b00_uram_rdata_o,
    input  logic [BANK_4K_NUM-1:0] [BANK_4K_WAY_NUM-1:0]                                b00_dram_cs_i,
    input  logic [BANK_4K_NUM-1:0] [BANK_4K_WAY_NUM-1:0]                                b00_dram_wr_i,
    input  logic [BANK_4K_NUM-1:0] [BANK_4K_WAY_NUM-1:0] [BANK_4K_SET_IDX_WIDTH-1:0]    b00_dram_addr_i,
    input  logic [BANK_4K_NUM-1:0] [BANK_4K_WAY_NUM-1:0] [DRAM_DAT_WIDTH-1:0]           b00_dram_wdata_i,
    output logic [BANK_4K_NUM-1:0] [BANK_4K_WAY_NUM-1:0] [DRAM_DAT_WIDTH-1:0]           b00_dram_rdata_o,
                                                                                        
    input  logic [BANK_2M_NUM-1:0] [BANK_2M_WAY_NUM-1:0]                                b01_tram_cs_i,
    input  logic [BANK_2M_NUM-1:0] [BANK_2M_WAY_NUM-1:0]                                b01_tram_wr_i,
    input  logic [BANK_2M_NUM-1:0] [BANK_2M_WAY_NUM-1:0] [BANK_2M_SET_IDX_WIDTH-1:0]    b01_tram_addr_i,
    input  logic [BANK_2M_NUM-1:0]  [BANK_2M_WAY_NUM-1:0] [TRAM_DAT_WIDTH-1:0]          b01_tram_wdata_i,
    output logic [BANK_2M_NUM-1:0]  [BANK_2M_WAY_NUM-1:0] [TRAM_DAT_WIDTH-1:0]          b01_tram_rdata_o,
    input  logic [BANK_2M_NUM-1:0] [BANK_2M_WAY_NUM-1:0]                                b01_iram_cs_i,
    input  logic [BANK_2M_NUM-1:0] [BANK_2M_WAY_NUM-1:0]                                b01_iram_wr_i,
    input  logic [BANK_2M_NUM-1:0] [BANK_2M_WAY_NUM-1:0] [BANK_2M_SET_IDX_WIDTH-1:0]    b01_iram_addr_i,
    input  logic [BANK_2M_NUM-1:0] [BANK_2M_WAY_NUM-1:0] [IRAM_DAT_WIDTH-1:0]           b01_iram_wdata_i,
    output logic [BANK_2M_NUM-1:0] [BANK_2M_WAY_NUM-1:0] [IRAM_DAT_WIDTH-1:0]           b01_iram_rdata_o,
    input  logic [BANK_2M_NUM-1:0]                                                      b01_uram_cs_i,
    input  logic [BANK_2M_NUM-1:0]                                                      b01_uram_wr_i,
    input  logic [BANK_2M_NUM-1:0] [BANK_2M_SET_IDX_WIDTH-1:0]                          b01_uram_addr_i,
    input  MTLB_UTAG_TYPE [BANK_2M_NUM-1:0]                                             b01_uram_wdata_i,
    output MTLB_UTAG_TYPE [BANK_2M_NUM-1:0]                                             b01_uram_rdata_o,
    input  logic [BANK_2M_NUM-1:0] [BANK_2M_WAY_NUM-1:0]                                b01_dram_cs_i,
    input  logic [BANK_2M_NUM-1:0] [BANK_2M_WAY_NUM-1:0]                                b01_dram_wr_i,
    input  logic [BANK_2M_NUM-1:0] [BANK_2M_WAY_NUM-1:0] [BANK_2M_SET_IDX_WIDTH-1:0]    b01_dram_addr_i,
    input  logic [BANK_2M_NUM-1:0] [BANK_2M_WAY_NUM-1:0] [DRAM_DAT_WIDTH-1:0]           b01_dram_wdata_i,
    output logic [BANK_2M_NUM-1:0] [BANK_2M_WAY_NUM-1:0] [DRAM_DAT_WIDTH-1:0]           b01_dram_rdata_o,
                                                                                        
    input  logic [BANK_1G_NUM-1:0] [BANK_1G_WAY_NUM-1:0]                                b10_tram_cs_i,
    input  logic [BANK_1G_NUM-1:0] [BANK_1G_WAY_NUM-1:0]                                b10_tram_wr_i,
    input  logic [BANK_1G_NUM-1:0] [BANK_1G_WAY_NUM-1:0] [BANK_1G_SET_IDX_WIDTH-1:0]    b10_tram_addr_i,
    input  logic [BANK_1G_NUM-1:0]  [BANK_1G_WAY_NUM-1:0] [TRAM_DAT_WIDTH-1:0]          b10_tram_wdata_i,
    output logic [BANK_1G_NUM-1:0]  [BANK_1G_WAY_NUM-1:0] [TRAM_DAT_WIDTH-1:0]          b10_tram_rdata_o,
    input  logic [BANK_1G_NUM-1:0] [BANK_1G_WAY_NUM-1:0]                                b10_iram_cs_i,
    input  logic [BANK_1G_NUM-1:0] [BANK_1G_WAY_NUM-1:0]                                b10_iram_wr_i,
    input  logic [BANK_1G_NUM-1:0] [BANK_1G_WAY_NUM-1:0] [BANK_1G_SET_IDX_WIDTH-1:0]    b10_iram_addr_i,
    input  logic [BANK_1G_NUM-1:0] [BANK_1G_WAY_NUM-1:0] [IRAM_DAT_WIDTH-1:0]           b10_iram_wdata_i,
    output logic [BANK_1G_NUM-1:0] [BANK_1G_WAY_NUM-1:0] [IRAM_DAT_WIDTH-1:0]           b10_iram_rdata_o,
    input  logic [BANK_1G_NUM-1:0]                                                      b10_uram_cs_i,
    input  logic [BANK_1G_NUM-1:0]                                                      b10_uram_wr_i,
    input  logic [BANK_1G_NUM-1:0] [BANK_1G_SET_IDX_WIDTH-1:0]                          b10_uram_addr_i,
    input  MTLB_UTAG_TYPE [BANK_1G_NUM-1:0]                                             b10_uram_wdata_i,
    output MTLB_UTAG_TYPE [BANK_1G_NUM-1:0]                                             b10_uram_rdata_o,
    input  logic [BANK_1G_NUM-1:0] [BANK_1G_WAY_NUM-1:0]                                b10_dram_cs_i,
    input  logic [BANK_1G_NUM-1:0] [BANK_1G_WAY_NUM-1:0]                                b10_dram_wr_i,
    input  logic [BANK_1G_NUM-1:0] [BANK_1G_WAY_NUM-1:0] [BANK_1G_SET_IDX_WIDTH-1:0]    b10_dram_addr_i,
    input  logic [BANK_1G_NUM-1:0] [BANK_1G_WAY_NUM-1:0] [DRAM_DAT_WIDTH-1:0]           b10_dram_wdata_i,
    output logic [BANK_1G_NUM-1:0] [BANK_1G_WAY_NUM-1:0] [DRAM_DAT_WIDTH-1:0]           b10_dram_rdata_o,
                                                                                        
    input  logic [BANK_0T_NUM-1:0] [BANK_0T_WAY_NUM-1:0]                                b11_tram_cs_i,
    input  logic [BANK_0T_NUM-1:0] [BANK_0T_WAY_NUM-1:0]                                b11_tram_wr_i,
    input  logic [BANK_0T_NUM-1:0] [BANK_0T_WAY_NUM-1:0] [BANK_0T_SET_IDX_WIDTH-1:0]    b11_tram_addr_i,
    input  logic [BANK_0T_NUM-1:0]  [BANK_0T_WAY_NUM-1:0] [TRAM_DAT_WIDTH-1:0]          b11_tram_wdata_i,
    output logic [BANK_0T_NUM-1:0]  [BANK_0T_WAY_NUM-1:0] [TRAM_DAT_WIDTH-1:0]          b11_tram_rdata_o,
    input  logic [BANK_0T_NUM-1:0] [BANK_0T_WAY_NUM-1:0]                                b11_iram_cs_i,
    input  logic [BANK_0T_NUM-1:0] [BANK_0T_WAY_NUM-1:0]                                b11_iram_wr_i,
    input  logic [BANK_0T_NUM-1:0] [BANK_0T_WAY_NUM-1:0] [BANK_0T_SET_IDX_WIDTH-1:0]    b11_iram_addr_i,
    input  logic [BANK_0T_NUM-1:0] [BANK_0T_WAY_NUM-1:0] [IRAM_DAT_WIDTH-1:0]           b11_iram_wdata_i,
    output logic [BANK_0T_NUM-1:0] [BANK_0T_WAY_NUM-1:0] [IRAM_DAT_WIDTH-1:0]           b11_iram_rdata_o,
    input  logic [BANK_0T_NUM-1:0]                                                      b11_uram_cs_i,
    input  logic [BANK_0T_NUM-1:0]                                                      b11_uram_wr_i,
    input  logic [BANK_0T_NUM-1:0] [BANK_0T_SET_IDX_WIDTH-1:0]                          b11_uram_addr_i,
    input  MTLB_UTAG_TYPE [BANK_0T_NUM-1:0]                                             b11_uram_wdata_i,
    output MTLB_UTAG_TYPE [BANK_0T_NUM-1:0]                                             b11_uram_rdata_o,
    input  logic [BANK_0T_NUM-1:0] [BANK_0T_WAY_NUM-1:0]                                b11_dram_cs_i,
    input  logic [BANK_0T_NUM-1:0] [BANK_0T_WAY_NUM-1:0]                                b11_dram_wr_i,
    input  logic [BANK_0T_NUM-1:0] [BANK_0T_WAY_NUM-1:0] [BANK_0T_SET_IDX_WIDTH-1:0]    b11_dram_addr_i,
    input  logic [BANK_0T_NUM-1:0] [BANK_0T_WAY_NUM-1:0] [DRAM_DAT_WIDTH-1:0]           b11_dram_wdata_i,
    output logic [BANK_0T_NUM-1:0] [BANK_0T_WAY_NUM-1:0] [DRAM_DAT_WIDTH-1:0]           b11_dram_rdata_o,                                                                                 
    input  logic                                                                        spare_in
);
//=== Declare ===
    localparam MAX_BANK_IDX_WIDTH_0 = (BANK_4K_IDX_WIDTH > BANK_2M_IDX_WIDTH) ? BANK_4K_IDX_WIDTH : BANK_2M_IDX_WIDTH;
    localparam MAX_BANK_IDX_WIDTH_1 = (BANK_1G_IDX_WIDTH > BANK_0T_IDX_WIDTH) ? BANK_1G_IDX_WIDTH : BANK_0T_IDX_WIDTH;
    localparam MAX_BANK_IDX_WIDTH   = (MAX_BANK_IDX_WIDTH_0 > MAX_BANK_IDX_WIDTH_1) ? MAX_BANK_IDX_WIDTH_0 : MAX_BANK_IDX_WIDTH_1;
    localparam MAX_BANK_NUM         = 2**MAX_BANK_IDX_WIDTH;

    localparam MAX_BANK_SET_IDX_WIDTH_0 = (BANK_4K_SET_IDX_WIDTH > BANK_2M_SET_IDX_WIDTH) ? BANK_4K_SET_IDX_WIDTH : BANK_2M_SET_IDX_WIDTH;
    localparam MAX_BANK_SET_IDX_WIDTH_1 = (BANK_1G_SET_IDX_WIDTH > BANK_0T_SET_IDX_WIDTH) ? BANK_1G_SET_IDX_WIDTH : BANK_0T_SET_IDX_WIDTH;
    localparam MAX_BANK_SET_IDX_WIDTH   = (MAX_BANK_SET_IDX_WIDTH_0 > MAX_BANK_SET_IDX_WIDTH_1) ? MAX_BANK_SET_IDX_WIDTH_0 : MAX_BANK_SET_IDX_WIDTH_1;
    localparam MAX_BANK_SET_NUM         = 2**MAX_BANK_SET_IDX_WIDTH;

    logic [MAX_BANK_SET_IDX_WIDTH-1:0]  ram_initial_scnt;
    logic                               ram_initial_done, ram_initial_done_ff;

    logic [BANK_4K_NUM-1:0] [BANK_4K_WAY_NUM-1:0]                               b00_tram_cs_mux;
    logic [BANK_4K_NUM-1:0] [BANK_4K_WAY_NUM-1:0]                               b00_tram_wr_mux;
    logic [BANK_4K_NUM-1:0] [BANK_4K_WAY_NUM-1:0] [BANK_4K_SET_IDX_WIDTH-1:0]   b00_tram_addr_mux;
    logic [BANK_4K_NUM-1:0]  [BANK_4K_WAY_NUM-1:0] [TRAM_DAT_WIDTH-1:0]         b00_tram_wdata_mux;
    logic [BANK_4K_NUM-1:0] [BANK_4K_WAY_NUM-1:0]                               b00_iram_cs_mux;
    logic [BANK_4K_NUM-1:0] [BANK_4K_WAY_NUM-1:0]                               b00_iram_wr_mux;
    logic [BANK_4K_NUM-1:0] [BANK_4K_WAY_NUM-1:0] [BANK_4K_SET_IDX_WIDTH-1:0]   b00_iram_addr_mux;
    logic [BANK_4K_NUM-1:0] [BANK_4K_WAY_NUM-1:0] [IRAM_DAT_WIDTH-1:0]          b00_iram_wdata_mux;
    logic [BANK_4K_NUM-1:0]                                                     b00_uram_cs_mux;
    logic [BANK_4K_NUM-1:0]                                                     b00_uram_wr_mux;
    logic [BANK_4K_NUM-1:0] [BANK_4K_SET_IDX_WIDTH-1:0]                         b00_uram_addr_mux;
    MTLB_UTAG_TYPE [BANK_4K_NUM-1:0]                                            b00_uram_wdata_mux;
    logic [BANK_4K_NUM-1:0] [BANK_4K_WAY_NUM-1:0]                               b00_dram_cs_mux;
    logic [BANK_4K_NUM-1:0] [BANK_4K_WAY_NUM-1:0]                               b00_dram_wr_mux;
    logic [BANK_4K_NUM-1:0] [BANK_4K_WAY_NUM-1:0] [BANK_4K_SET_IDX_WIDTH-1:0]   b00_dram_addr_mux;
    logic [BANK_4K_NUM-1:0] [BANK_4K_WAY_NUM-1:0] [DRAM_DAT_WIDTH-1:0]          b00_dram_wdata_mux;

    logic [BANK_2M_NUM-1:0] [BANK_2M_WAY_NUM-1:0]                               b01_tram_cs_mux;
    logic [BANK_2M_NUM-1:0] [BANK_2M_WAY_NUM-1:0]                               b01_tram_wr_mux;
    logic [BANK_2M_NUM-1:0] [BANK_2M_WAY_NUM-1:0] [BANK_2M_SET_IDX_WIDTH-1:0]   b01_tram_addr_mux;
    logic [BANK_2M_NUM-1:0]  [BANK_2M_WAY_NUM-1:0] [TRAM_DAT_WIDTH-1:0]         b01_tram_wdata_mux;
    logic [BANK_2M_NUM-1:0] [BANK_2M_WAY_NUM-1:0]                               b01_iram_cs_mux;
    logic [BANK_2M_NUM-1:0] [BANK_2M_WAY_NUM-1:0]                               b01_iram_wr_mux;
    logic [BANK_2M_NUM-1:0] [BANK_2M_WAY_NUM-1:0] [BANK_2M_SET_IDX_WIDTH-1:0]   b01_iram_addr_mux;
    logic [BANK_2M_NUM-1:0] [BANK_2M_WAY_NUM-1:0] [IRAM_DAT_WIDTH-1:0]          b01_iram_wdata_mux;
    logic [BANK_2M_NUM-1:0]                                                     b01_uram_cs_mux;
    logic [BANK_2M_NUM-1:0]                                                     b01_uram_wr_mux;
    logic [BANK_2M_NUM-1:0] [BANK_2M_SET_IDX_WIDTH-1:0]                         b01_uram_addr_mux;
    MTLB_UTAG_TYPE [BANK_2M_NUM-1:0]                                            b01_uram_wdata_mux;
    logic [BANK_2M_NUM-1:0] [BANK_2M_WAY_NUM-1:0]                               b01_dram_cs_mux;
    logic [BANK_2M_NUM-1:0] [BANK_2M_WAY_NUM-1:0]                               b01_dram_wr_mux;
    logic [BANK_2M_NUM-1:0] [BANK_2M_WAY_NUM-1:0] [BANK_2M_SET_IDX_WIDTH-1:0]   b01_dram_addr_mux;
    logic [BANK_2M_NUM-1:0] [BANK_2M_WAY_NUM-1:0] [DRAM_DAT_WIDTH-1:0]          b01_dram_wdata_mux;

    logic [BANK_1G_NUM-1:0] [BANK_1G_WAY_NUM-1:0]                               b10_tram_cs_mux;
    logic [BANK_1G_NUM-1:0] [BANK_1G_WAY_NUM-1:0]                               b10_tram_wr_mux;
    logic [BANK_1G_NUM-1:0] [BANK_1G_WAY_NUM-1:0] [BANK_1G_SET_IDX_WIDTH-1:0]   b10_tram_addr_mux;
    logic [BANK_1G_NUM-1:0]  [BANK_1G_WAY_NUM-1:0] [TRAM_DAT_WIDTH-1:0]         b10_tram_wdata_mux;
    logic [BANK_1G_NUM-1:0] [BANK_1G_WAY_NUM-1:0]                               b10_iram_cs_mux;
    logic [BANK_1G_NUM-1:0] [BANK_1G_WAY_NUM-1:0]                               b10_iram_wr_mux;
    logic [BANK_1G_NUM-1:0] [BANK_1G_WAY_NUM-1:0] [BANK_1G_SET_IDX_WIDTH-1:0]   b10_iram_addr_mux;
    logic [BANK_1G_NUM-1:0] [BANK_1G_WAY_NUM-1:0] [IRAM_DAT_WIDTH-1:0]          b10_iram_wdata_mux;
    logic [BANK_1G_NUM-1:0]                                                     b10_uram_cs_mux;
    logic [BANK_1G_NUM-1:0]                                                     b10_uram_wr_mux;
    logic [BANK_1G_NUM-1:0] [BANK_1G_SET_IDX_WIDTH-1:0]                         b10_uram_addr_mux;
    MTLB_UTAG_TYPE [BANK_1G_NUM-1:0]                                            b10_uram_wdata_mux;
    logic [BANK_1G_NUM-1:0] [BANK_1G_WAY_NUM-1:0]                               b10_dram_cs_mux;
    logic [BANK_1G_NUM-1:0] [BANK_1G_WAY_NUM-1:0]                               b10_dram_wr_mux;
    logic [BANK_1G_NUM-1:0] [BANK_1G_WAY_NUM-1:0] [BANK_1G_SET_IDX_WIDTH-1:0]   b10_dram_addr_mux;
    logic [BANK_1G_NUM-1:0] [BANK_1G_WAY_NUM-1:0] [DRAM_DAT_WIDTH-1:0]          b10_dram_wdata_mux;

    logic [BANK_0T_NUM-1:0] [BANK_0T_WAY_NUM-1:0]                               b11_tram_cs_mux;
    logic [BANK_0T_NUM-1:0] [BANK_0T_WAY_NUM-1:0]                               b11_tram_wr_mux;
    logic [BANK_0T_NUM-1:0] [BANK_0T_WAY_NUM-1:0] [BANK_0T_SET_IDX_WIDTH-1:0]   b11_tram_addr_mux;
    logic [BANK_0T_NUM-1:0]  [BANK_0T_WAY_NUM-1:0] [TRAM_DAT_WIDTH-1:0]         b11_tram_wdata_mux;
    logic [BANK_0T_NUM-1:0] [BANK_0T_WAY_NUM-1:0]                               b11_iram_cs_mux;
    logic [BANK_0T_NUM-1:0] [BANK_0T_WAY_NUM-1:0]                               b11_iram_wr_mux;
    logic [BANK_0T_NUM-1:0] [BANK_0T_WAY_NUM-1:0] [BANK_0T_SET_IDX_WIDTH-1:0]   b11_iram_addr_mux;
    logic [BANK_0T_NUM-1:0] [BANK_0T_WAY_NUM-1:0] [IRAM_DAT_WIDTH-1:0]          b11_iram_wdata_mux;
    logic [BANK_0T_NUM-1:0]                                                     b11_uram_cs_mux;
    logic [BANK_0T_NUM-1:0]                                                     b11_uram_wr_mux;
    logic [BANK_0T_NUM-1:0] [BANK_0T_SET_IDX_WIDTH-1:0]                         b11_uram_addr_mux;
    MTLB_UTAG_TYPE [BANK_0T_NUM-1:0]                                            b11_uram_wdata_mux;
    logic [BANK_0T_NUM-1:0] [BANK_0T_WAY_NUM-1:0]                               b11_dram_cs_mux;
    logic [BANK_0T_NUM-1:0] [BANK_0T_WAY_NUM-1:0]                               b11_dram_wr_mux;
    logic [BANK_0T_NUM-1:0] [BANK_0T_WAY_NUM-1:0] [BANK_0T_SET_IDX_WIDTH-1:0]   b11_dram_addr_mux;
    logic [BANK_0T_NUM-1:0] [BANK_0T_WAY_NUM-1:0] [DRAM_DAT_WIDTH-1:0]          b11_dram_wdata_mux;

//=== MainCode ===
    always@(posedge clk or negedge rstn) begin
        if(~rstn) begin
            ram_initial_scnt <= 'd0;
        end
        else if(~(ram_initial_done | ram_initial_done_ff)) begin
            ram_initial_scnt <= ram_initial_scnt+'d1;
        end
    end
    
    assign ram_initial_done = ( ram_initial_scnt=={MAX_BANK_SET_IDX_WIDTH{1'b1}} );
    
    always@(posedge clk or negedge rstn) begin
        if(~rstn)
            ram_initial_done_ff <= 1'b0;
        else if(ram_initial_done)
            ram_initial_done_ff <= 1'b1;
    end
    
    assign ram_initial_done_o = ram_initial_done_ff;
//=== RAM Inst
//=== 4K
genvar r4k_b, r4k_w;
generate
    for(r4k_b=0; r4k_b<BANK_4K_NUM; r4k_b++) begin : ram4k_inst_gen
        for(r4k_w=0; r4k_w<BANK_4K_WAY_NUM; r4k_w++) begin : way4k_inst_gen
            assign b00_tram_cs_mux[r4k_b][r4k_w]    = ram_initial_done_ff ? b00_tram_cs_i[r4k_b][r4k_w]    : 'd0;
            assign b00_tram_wr_mux[r4k_b][r4k_w]    = ram_initial_done_ff ? b00_tram_wr_i[r4k_b][r4k_w]    : 'd0;
            assign b00_tram_addr_mux[r4k_b][r4k_w]  = ram_initial_done_ff ? b00_tram_addr_i[r4k_b][r4k_w]  : ram_initial_scnt[BANK_4K_SET_IDX_WIDTH-1:0];
            assign b00_tram_wdata_mux[r4k_b][r4k_w] = ram_initial_done_ff ? b00_tram_wdata_i[r4k_b][r4k_w] : 'd0;
            sram_acd_16x121 #(
            .AWIDTH                 (BANK_4K_SET_IDX_WIDTH  ), // = 4,
            .DWIDTH                 (TRAM_DAT_WIDTH         )  // = 121            
            ) U_tram_4k(
            .RW0_clk                (clk                                ),
            .RW0_addr               (b00_tram_addr_mux[r4k_b][r4k_w]    ),
            .RW0_en                 (~b00_tram_cs_mux[r4k_b][r4k_w]     ),
            .RW0_wmode              (~b00_tram_wr_mux[r4k_b][r4k_w]     ),
            .RW0_wdata              (b00_tram_wdata_mux[r4k_b][r4k_w]   ),
            .RW0_rdata              (b00_tram_rdata_o[r4k_b][r4k_w]     )
            );
            assign b00_iram_cs_mux[r4k_b][r4k_w]    = ram_initial_done_ff ? b00_iram_cs_i[r4k_b][r4k_w]    : 'd0;
            assign b00_iram_wr_mux[r4k_b][r4k_w]    = ram_initial_done_ff ? b00_iram_wr_i[r4k_b][r4k_w]    : 'd0;
            assign b00_iram_addr_mux[r4k_b][r4k_w]  = ram_initial_done_ff ? b00_iram_addr_i[r4k_b][r4k_w]  : ram_initial_scnt[BANK_4K_SET_IDX_WIDTH-1:0];
            assign b00_iram_wdata_mux[r4k_b][r4k_w] = ram_initial_done_ff ? b00_iram_wdata_i[r4k_b][r4k_w] : 'd0;
            sram_acd_16x95 #(
            .AWIDTH                 (BANK_4K_SET_IDX_WIDTH  ), // = 4,
            .DWIDTH                 (IRAM_DAT_WIDTH         )  // = 95            
            ) U_iram_4k(
            .RW0_clk                (clk                                ),
            .RW0_addr               (b00_iram_addr_mux[r4k_b][r4k_w]    ),
            .RW0_en                 (~b00_iram_cs_mux[r4k_b][r4k_w]     ),
            .RW0_wmode              (~b00_iram_wr_mux[r4k_b][r4k_w]     ),
            .RW0_wdata              (b00_iram_wdata_mux[r4k_b][r4k_w]   ),
            .RW0_rdata              (b00_iram_rdata_o[r4k_b][r4k_w]     )
            );
            assign b00_dram_cs_mux[r4k_b][r4k_w]    = ram_initial_done_ff ? b00_dram_cs_i[r4k_b][r4k_w]    : 'd0;
            assign b00_dram_wr_mux[r4k_b][r4k_w]    = ram_initial_done_ff ? b00_dram_wr_i[r4k_b][r4k_w]    : 'd0;
            assign b00_dram_addr_mux[r4k_b][r4k_w]  = ram_initial_done_ff ? b00_dram_addr_i[r4k_b][r4k_w]  : ram_initial_scnt[BANK_4K_SET_IDX_WIDTH-1:0];
            assign b00_dram_wdata_mux[r4k_b][r4k_w] = ram_initial_done_ff ? b00_dram_wdata_i[r4k_b][r4k_w] : 'd0;
            sram_acd_16x87 #(
            .AWIDTH                 (BANK_4K_SET_IDX_WIDTH  ), // = 4,
            .DWIDTH                 (DRAM_DAT_WIDTH         )  // = 87           
            ) U_dram_4k(
            .RW0_clk                (clk                                ),
            .RW0_addr               (b00_dram_addr_mux[r4k_b][r4k_w]    ),
            .RW0_en                 (~b00_dram_cs_mux[r4k_b][r4k_w]     ),
            .RW0_wmode              (~b00_dram_wr_mux[r4k_b][r4k_w]     ),
            .RW0_wdata              (b00_dram_wdata_mux[r4k_b][r4k_w]   ),
            .RW0_rdata              (b00_dram_rdata_o[r4k_b][r4k_w]     )
            );
        end
            assign b00_uram_cs_mux[r4k_b]    = ram_initial_done_ff ? b00_uram_cs_i[r4k_b]    : 'd0;
            assign b00_uram_wr_mux[r4k_b]    = ram_initial_done_ff ? b00_uram_wr_i[r4k_b]    : 'd0;
            assign b00_uram_addr_mux[r4k_b]  = ram_initial_done_ff ? b00_uram_addr_i[r4k_b]  : ram_initial_scnt[BANK_4K_SET_IDX_WIDTH-1:0];
            assign b00_uram_wdata_mux[r4k_b] = ram_initial_done_ff ? b00_uram_wdata_i[r4k_b] : 'd0;
            sram_acd_1p #(
            .AWIDTH                 (BANK_4K_SET_IDX_WIDTH  ), // = 4
            .DWIDTH                 ($bits(MTLB_UTAG_TYPE)  )  // = 15           
            ) U_uram_4k(
            .RW0_clk                (clk                         ),
            .RW0_addr               (b00_uram_addr_mux[r4k_b]    ),
            .RW0_en                 (~b00_uram_cs_mux[r4k_b]     ),
            .RW0_wmode              (~b00_uram_wr_mux[r4k_b]     ),
            .RW0_wdata              (b00_uram_wdata_mux[r4k_b]   ),
            .RW0_rdata              (b00_uram_rdata_o[r4k_b]     )
            );
    end
endgenerate


//=== 2M
genvar r2m_b, r2m_w;
generate
    for(r2m_b=0; r2m_b<BANK_2M_NUM; r2m_b++) begin : ram2m_inst_gen
        for(r2m_w=0; r2m_w<BANK_2M_WAY_NUM; r2m_w++) begin : way2m_inst_gen
            assign b01_tram_cs_mux[r2m_b][r2m_w]    = ram_initial_done_ff ? b01_tram_cs_i[r2m_b][r2m_w]    : 'd0;
            assign b01_tram_wr_mux[r2m_b][r2m_w]    = ram_initial_done_ff ? b01_tram_wr_i[r2m_b][r2m_w]    : 'd0;
            assign b01_tram_addr_mux[r2m_b][r2m_w]  = ram_initial_done_ff ? b01_tram_addr_i[r2m_b][r2m_w]  : ram_initial_scnt[BANK_2M_SET_IDX_WIDTH-1:0];
            assign b01_tram_wdata_mux[r2m_b][r2m_w] = ram_initial_done_ff ? b01_tram_wdata_i[r2m_b][r2m_w] : 'd0;
            sram_acd_1p #(
            .AWIDTH                 (BANK_2M_SET_IDX_WIDTH  ), // = 2,
            .DWIDTH                 (TRAM_DAT_WIDTH         )  // = 121            
            ) U_tram_2m (
            .RW0_clk                (clk                                ),
            .RW0_addr               (b01_tram_addr_mux[r2m_b][r2m_w]    ),
            .RW0_en                 (~b01_tram_cs_mux[r2m_b][r2m_w]     ),
            .RW0_wmode              (~b01_tram_wr_mux[r2m_b][r2m_w]     ),
            .RW0_wdata              (b01_tram_wdata_mux[r2m_b][r2m_w]   ),
            .RW0_rdata              (b01_tram_rdata_o[r2m_b][r2m_w]     )
            );
            assign b01_iram_cs_mux[r2m_b][r2m_w]    = ram_initial_done_ff ? b01_iram_cs_i[r2m_b][r2m_w]    : 'd0;
            assign b01_iram_wr_mux[r2m_b][r2m_w]    = ram_initial_done_ff ? b01_iram_wr_i[r2m_b][r2m_w]    : 'd0;
            assign b01_iram_addr_mux[r2m_b][r2m_w]  = ram_initial_done_ff ? b01_iram_addr_i[r2m_b][r2m_w]  : ram_initial_scnt[BANK_2M_SET_IDX_WIDTH-1:0];
            assign b01_iram_wdata_mux[r2m_b][r2m_w] = ram_initial_done_ff ? b01_iram_wdata_i[r2m_b][r2m_w] : 'd0;
            sram_acd_1p #(
            .AWIDTH                 (BANK_2M_SET_IDX_WIDTH  ), // = 2,
            .DWIDTH                 (IRAM_DAT_WIDTH         )  // = 95            
            ) U_iram_2m(
            .RW0_clk                (clk                                ),
            .RW0_addr               (b01_iram_addr_mux[r2m_b][r2m_w]    ),
            .RW0_en                 (~b01_iram_cs_mux[r2m_b][r2m_w]     ),
            .RW0_wmode              (~b01_iram_wr_mux[r2m_b][r2m_w]     ),
            .RW0_wdata              (b01_iram_wdata_mux[r2m_b][r2m_w]   ),
            .RW0_rdata              (b01_iram_rdata_o[r2m_b][r2m_w]     )
            );
            assign b01_dram_cs_mux[r2m_b][r2m_w]    = ram_initial_done_ff ? b01_dram_cs_i[r2m_b][r2m_w]    : 'd0;
            assign b01_dram_wr_mux[r2m_b][r2m_w]    = ram_initial_done_ff ? b01_dram_wr_i[r2m_b][r2m_w]    : 'd0;
            assign b01_dram_addr_mux[r2m_b][r2m_w]  = ram_initial_done_ff ? b01_dram_addr_i[r2m_b][r2m_w]  : ram_initial_scnt[BANK_2M_SET_IDX_WIDTH-1:0];
            assign b01_dram_wdata_mux[r2m_b][r2m_w] = ram_initial_done_ff ? b01_dram_wdata_i[r2m_b][r2m_w] : 'd0;
            sram_acd_1p #(
            .AWIDTH                 (BANK_2M_SET_IDX_WIDTH  ), // = 2,
            .DWIDTH                 (DRAM_DAT_WIDTH         )  // = 87           
            ) U_dram_2m(
            .RW0_clk                (clk                                ),
            .RW0_addr               (b01_dram_addr_mux[r2m_b][r2m_w]    ),
            .RW0_en                 (~b01_dram_cs_mux[r2m_b][r2m_w]     ),
            .RW0_wmode              (~b01_dram_wr_mux[r2m_b][r2m_w]     ),
            .RW0_wdata              (b01_dram_wdata_mux[r2m_b][r2m_w]   ),
            .RW0_rdata              (b01_dram_rdata_o[r2m_b][r2m_w]     )
            );
        end
            assign b01_uram_cs_mux[r2m_b]    = ram_initial_done_ff ? b01_uram_cs_i[r2m_b]    : 'd0;
            assign b01_uram_wr_mux[r2m_b]    = ram_initial_done_ff ? b01_uram_wr_i[r2m_b]    : 'd0;
            assign b01_uram_addr_mux[r2m_b]  = ram_initial_done_ff ? b01_uram_addr_i[r2m_b]  : ram_initial_scnt[BANK_2M_SET_IDX_WIDTH-1:0];
            assign b01_uram_wdata_mux[r2m_b] = ram_initial_done_ff ? b01_uram_wdata_i[r2m_b] : 'd0;
            sram_acd_1p #(
            .AWIDTH                 (BANK_2M_SET_IDX_WIDTH  ), // = 2
            .DWIDTH                 ($bits(MTLB_UTAG_TYPE)  )  // = 15           
            ) U_uram_2m(
            .RW0_clk                (clk                         ),
            .RW0_addr               (b01_uram_addr_mux[r2m_b]    ),
            .RW0_en                 (~b01_uram_cs_mux[r2m_b]     ),
            .RW0_wmode              (~b01_uram_wr_mux[r2m_b]     ),
            .RW0_wdata              (b01_uram_wdata_mux[r2m_b]   ),
            .RW0_rdata              (b01_uram_rdata_o[r2m_b]     )
            );
    end
endgenerate


//=== 1G
genvar r1g_b, r1g_w;
generate
    for(r1g_b=0; r1g_b<BANK_1G_NUM; r1g_b++) begin : ram1g_inst_gen
        for(r1g_w=0; r1g_w<BANK_1G_WAY_NUM; r1g_w++) begin : way1g_inst_gen
            assign b10_tram_cs_mux[r1g_b][r1g_w]    = ram_initial_done_ff ? b10_tram_cs_i[r1g_b][r1g_w]    : 'd0;
            assign b10_tram_wr_mux[r1g_b][r1g_w]    = ram_initial_done_ff ? b10_tram_wr_i[r1g_b][r1g_w]    : 'd0;
            assign b10_tram_addr_mux[r1g_b][r1g_w]  = ram_initial_done_ff ? b10_tram_addr_i[r1g_b][r1g_w]  : ram_initial_scnt[BANK_1G_SET_IDX_WIDTH-1:0];
            assign b10_tram_wdata_mux[r1g_b][r1g_w] = ram_initial_done_ff ? b10_tram_wdata_i[r1g_b][r1g_w] : 'd0;
            sram_acd_1p #(
            .AWIDTH                 (BANK_1G_SET_IDX_WIDTH  ), // = 1,
            .DWIDTH                 (TRAM_DAT_WIDTH         )  // = 121            
            ) U_tram_1g(
            .RW0_clk                (clk                                ),
            .RW0_addr               (b10_tram_addr_mux[r1g_b][r1g_w]    ),
            .RW0_en                 (~b10_tram_cs_mux[r1g_b][r1g_w]     ),
            .RW0_wmode              (~b10_tram_wr_mux[r1g_b][r1g_w]     ),
            .RW0_wdata              (b10_tram_wdata_mux[r1g_b][r1g_w]   ),
            .RW0_rdata              (b10_tram_rdata_o[r1g_b][r1g_w]     )
            );
            assign b10_iram_cs_mux[r1g_b][r1g_w]    = ram_initial_done_ff ? b10_iram_cs_i[r1g_b][r1g_w]    : 'd0;
            assign b10_iram_wr_mux[r1g_b][r1g_w]    = ram_initial_done_ff ? b10_iram_wr_i[r1g_b][r1g_w]    : 'd0;
            assign b10_iram_addr_mux[r1g_b][r1g_w]  = ram_initial_done_ff ? b10_iram_addr_i[r1g_b][r1g_w]  : ram_initial_scnt[BANK_1G_SET_IDX_WIDTH-1:0];
            assign b10_iram_wdata_mux[r1g_b][r1g_w] = ram_initial_done_ff ? b10_iram_wdata_i[r1g_b][r1g_w] : 'd0;
            sram_acd_1p #(
            .AWIDTH                 (BANK_1G_SET_IDX_WIDTH  ), // = 1,
            .DWIDTH                 (IRAM_DAT_WIDTH         )  // = 95            
            ) U_iram_1g(
            .RW0_clk                (clk                                ),
            .RW0_addr               (b10_iram_addr_mux[r1g_b][r1g_w]    ),
            .RW0_en                 (~b10_iram_cs_mux[r1g_b][r1g_w]     ),
            .RW0_wmode              (~b10_iram_wr_mux[r1g_b][r1g_w]     ),
            .RW0_wdata              (b10_iram_wdata_mux[r1g_b][r1g_w]   ),
            .RW0_rdata              (b10_iram_rdata_o[r1g_b][r1g_w]     )
            );

            assign b10_dram_cs_mux[r1g_b][r1g_w]    = ram_initial_done_ff ? b10_dram_cs_i[r1g_b][r1g_w]    : 'd0;
            assign b10_dram_wr_mux[r1g_b][r1g_w]    = ram_initial_done_ff ? b10_dram_wr_i[r1g_b][r1g_w]    : 'd0;
            assign b10_dram_addr_mux[r1g_b][r1g_w]  = ram_initial_done_ff ? b10_dram_addr_i[r1g_b][r1g_w]  : ram_initial_scnt[BANK_1G_SET_IDX_WIDTH-1:0];
            assign b10_dram_wdata_mux[r1g_b][r1g_w] = ram_initial_done_ff ? b10_dram_wdata_i[r1g_b][r1g_w] : 'd0;
            sram_acd_1p #(
            .AWIDTH                 (BANK_1G_SET_IDX_WIDTH  ), // = 1,
            .DWIDTH                 (DRAM_DAT_WIDTH         )  // = 87           
            ) U_dram_1g(
            .RW0_clk                (clk                                ),
            .RW0_addr               (b10_dram_addr_mux[r1g_b][r1g_w]    ),
            .RW0_en                 (~b10_dram_cs_mux[r1g_b][r1g_w]     ),
            .RW0_wmode              (~b10_dram_wr_mux[r1g_b][r1g_w]     ),
            .RW0_wdata              (b10_dram_wdata_mux[r1g_b][r1g_w]   ),
            .RW0_rdata              (b10_dram_rdata_o[r1g_b][r1g_w]     )
            );

        end
            assign b10_uram_cs_mux[r1g_b]    = ram_initial_done_ff ? b10_uram_cs_i[r1g_b]    : 'd0;
            assign b10_uram_wr_mux[r1g_b]    = ram_initial_done_ff ? b10_uram_wr_i[r1g_b]    : 'd0;
            assign b10_uram_addr_mux[r1g_b]  = ram_initial_done_ff ? b10_uram_addr_i[r1g_b]  : ram_initial_scnt[BANK_1G_SET_IDX_WIDTH-1:0];
            assign b10_uram_wdata_mux[r1g_b] = ram_initial_done_ff ? b10_uram_wdata_i[r1g_b] : 'd0;
            sram_acd_1p #(
            .AWIDTH                 (BANK_1G_SET_IDX_WIDTH  ), // = 1
            .DWIDTH                 ($bits(MTLB_UTAG_TYPE)  )  // = 15           
            ) U_uram_1g(
            .RW0_clk                (clk                         ),
            .RW0_addr               (b10_uram_addr_mux[r1g_b]    ),
            .RW0_en                 (~b10_uram_cs_mux[r1g_b]     ),
            .RW0_wmode              (~b10_uram_wr_mux[r1g_b]     ),
            .RW0_wdata              (b10_uram_wdata_mux[r1g_b]   ),
            .RW0_rdata              (b10_uram_rdata_o[r1g_b]     )
            );
    end
endgenerate


//=== 0T
genvar r0t_b, r0t_w;
generate
    for(r0t_b=0; r0t_b<BANK_0T_NUM; r0t_b++) begin : ram0t_inst_gen
        for(r0t_w=0; r0t_w<BANK_0T_WAY_NUM; r0t_w++) begin : way0t_inst_gen
            assign b11_tram_cs_mux[r0t_b][r0t_w]    = ram_initial_done_ff ? b11_tram_cs_i[r0t_b][r0t_w]    : 'd0;
            assign b11_tram_wr_mux[r0t_b][r0t_w]    = ram_initial_done_ff ? b11_tram_wr_i[r0t_b][r0t_w]    : 'd0;
            assign b11_tram_addr_mux[r0t_b][r0t_w]  = ram_initial_done_ff ? b11_tram_addr_i[r0t_b][r0t_w]  : ram_initial_scnt[BANK_0T_SET_IDX_WIDTH-1:0];
            assign b11_tram_wdata_mux[r0t_b][r0t_w] = ram_initial_done_ff ? b11_tram_wdata_i[r0t_b][r0t_w] : 'd0;
            sram_acd_1p #(
            .AWIDTH                 (BANK_0T_SET_IDX_WIDTH  ), // = 1,
            .DWIDTH                 (TRAM_DAT_WIDTH         )  // = 121            
            ) U_tram_0t(
            .RW0_clk                (clk                                ),
            .RW0_addr               (b11_tram_addr_mux[r0t_b][r0t_w]    ),
            .RW0_en                 (~b11_tram_cs_mux[r0t_b][r0t_w]     ),
            .RW0_wmode              (~b11_tram_wr_mux[r0t_b][r0t_w]     ),
            .RW0_wdata              (b11_tram_wdata_mux[r0t_b][r0t_w]   ),
            .RW0_rdata              (b11_tram_rdata_o[r0t_b][r0t_w]     )
            );
            assign b11_iram_cs_mux[r0t_b][r0t_w]    = ram_initial_done_ff ? b11_iram_cs_i[r0t_b][r0t_w]    : 'd0;
            assign b11_iram_wr_mux[r0t_b][r0t_w]    = ram_initial_done_ff ? b11_iram_wr_i[r0t_b][r0t_w]    : 'd0;
            assign b11_iram_addr_mux[r0t_b][r0t_w]  = ram_initial_done_ff ? b11_iram_addr_i[r0t_b][r0t_w]  : ram_initial_scnt[BANK_0T_SET_IDX_WIDTH-1:0];
            assign b11_iram_wdata_mux[r0t_b][r0t_w] = ram_initial_done_ff ? b11_iram_wdata_i[r0t_b][r0t_w] : 'd0;
            sram_acd_1p #(
            .AWIDTH                 (BANK_0T_SET_IDX_WIDTH  ), // = 1,
            .DWIDTH                 (IRAM_DAT_WIDTH         )  // = 95            
            ) U_iram_0t(
            .RW0_clk                (clk                                ),
            .RW0_addr               (b11_iram_addr_mux[r0t_b][r0t_w]    ),
            .RW0_en                 (~b11_iram_cs_mux[r0t_b][r0t_w]     ),
            .RW0_wmode              (~b11_iram_wr_mux[r0t_b][r0t_w]     ),
            .RW0_wdata              (b11_iram_wdata_mux[r0t_b][r0t_w]   ),
            .RW0_rdata              (b11_iram_rdata_o[r0t_b][r0t_w]     )
            );

            assign b11_dram_cs_mux[r0t_b][r0t_w]    = ram_initial_done_ff ? b11_dram_cs_i[r0t_b][r0t_w]    : 'd0;
            assign b11_dram_wr_mux[r0t_b][r0t_w]    = ram_initial_done_ff ? b11_dram_wr_i[r0t_b][r0t_w]    : 'd0;
            assign b11_dram_addr_mux[r0t_b][r0t_w]  = ram_initial_done_ff ? b11_dram_addr_i[r0t_b][r0t_w]  : ram_initial_scnt[BANK_0T_SET_IDX_WIDTH-1:0];
            assign b11_dram_wdata_mux[r0t_b][r0t_w] = ram_initial_done_ff ? b11_dram_wdata_i[r0t_b][r0t_w] : 'd0;
            sram_acd_1p #(
            .AWIDTH                 (BANK_0T_SET_IDX_WIDTH  ), // = 1,
            .DWIDTH                 (DRAM_DAT_WIDTH         )  // = 87           
            ) U_dram_0t(
            .RW0_clk                (clk                                ),
            .RW0_addr               (b11_dram_addr_mux[r0t_b][r0t_w]    ),
            .RW0_en                 (~b11_dram_cs_mux[r0t_b][r0t_w]     ),
            .RW0_wmode              (~b11_dram_wr_mux[r0t_b][r0t_w]     ),
            .RW0_wdata              (b11_dram_wdata_mux[r0t_b][r0t_w]   ),
            .RW0_rdata              (b11_dram_rdata_o[r0t_b][r0t_w]     )
            );

        end
            assign b11_uram_cs_mux[r0t_b]    = ram_initial_done_ff ? b11_uram_cs_i[r0t_b]    : 'd0;
            assign b11_uram_wr_mux[r0t_b]    = ram_initial_done_ff ? b11_uram_wr_i[r0t_b]    : 'd0;
            assign b11_uram_addr_mux[r0t_b]  = ram_initial_done_ff ? b11_uram_addr_i[r0t_b]  : ram_initial_scnt[BANK_0T_SET_IDX_WIDTH-1:0];
            assign b11_uram_wdata_mux[r0t_b] = ram_initial_done_ff ? b11_uram_wdata_i[r0t_b] : 'd0;
            sram_acd_1p #(
            .AWIDTH                 (BANK_0T_SET_IDX_WIDTH  ), // = 2
            .DWIDTH                 ($bits(MTLB_UTAG_TYPE)  )  // = 15           
            ) U_uram_0t(
            .RW0_clk                (clk                         ),
            .RW0_addr               (b11_uram_addr_mux[r0t_b]    ),
            .RW0_en                 (~b11_uram_cs_mux[r0t_b]     ),
            .RW0_wmode              (~b11_uram_wr_mux[r0t_b]     ),
            .RW0_wdata              (b11_uram_wdata_mux[r0t_b]   ),
            .RW0_rdata              (b11_uram_rdata_o[r0t_b]     )
            );
    end
endgenerate

endmodule
