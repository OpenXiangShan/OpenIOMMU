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

module iommu_acd_mtlb_bank_rd0 #( 
    parameter   BANK_TYPE                           = 2'b00,    // 00:4K  01:2M  10:1G  11:512G
    parameter type          BANK_REQ_TYPE                       = iommu_acd_pkg::bank_req_t,
    parameter type          INVALID_REQ_TYPE                    = iommu_acd_pkg::INVALID_REQ_TYPE,
    parameter type          LOOKUP_REQ_TYPE                     = iommu_acd_pkg::lookup_req_t,
    parameter type          LOOKUP_ACK_TYPE                     = iommu_acd_pkg::lookup_ack_t,
    parameter type          UPDATE_REQ_TYPE                     = iommu_acd_pkg::update_req_t,
    parameter type          BANK_LKP_REQ_TYPE                   = iommu_acd_pkg::bank_lkp_req_t,
    parameter type          BANK_LKP_ACK_TYPE                   = iommu_acd_pkg::bank_lkp_ack_t,
    parameter type          BANK_UPD_REQ_TYPE                   = iommu_acd_pkg::bank_upd_req_t,
    parameter type          BANK_UPD_ACK_TYPE                   = iommu_acd_pkg::bank_upd_ack_t,
    parameter type          BANK_INV_REQ_TYPE                   = iommu_acd_pkg::bank_inv_req_t,
    parameter type          BANK_INV_ACK_TYPE                   = iommu_acd_pkg::bank_inv_ack_t,
    parameter   CABIN_LKP_IDX_WIDTH                 = iommu_acd_pkg::CABIN_LKP_IDX_WIDTH,
    parameter   CABIN_UPD_IDX_WIDTH                 = iommu_acd_pkg::CABIN_UPD_IDX_WIDTH,
    parameter   CABIN_INV_IDX_WIDTH                 = iommu_acd_pkg::CABIN_INV_IDX_WIDTH,
    parameter   BANK_IDX_WIDTH                      = iommu_acd_pkg::MAX_BANK_IDX_WIDTH,
    parameter   BANK_SET_IDX_WIDTH                  = iommu_acd_pkg::MAX_BANK_SET_IDX_WIDTH,
    parameter   BANK_WAY_IDX_WIDTH                  = iommu_acd_pkg::MAX_BANK_WAY_IDX_WIDTH,
    parameter   CABIN_LKP_NUM                       = 2**CABIN_LKP_IDX_WIDTH,
    parameter   CABIN_UPD_NUM                       = 2**CABIN_UPD_IDX_WIDTH,
    parameter   CABIN_INV_NUM                       = 2**CABIN_INV_IDX_WIDTH,
    parameter   BANK_NUM                            = 2**BANK_IDX_WIDTH,
    parameter   BANK_SET_NUM                        = 2**BANK_SET_IDX_WIDTH,
    parameter   BANK_WAY_NUM                        = 2**BANK_WAY_IDX_WIDTH,
    parameter   SPARE_PARAM                         = 0
)(                                                                                                                   
    input  logic                                                clk,
    input  logic                                                rstn,
    // REQ INPUT                                                
    input  logic                                                bank_req_valid_i,
    output logic                                                bank_req_ready_o,
    input  BANK_REQ_TYPE                                        bank_req_i,
    // REQ PIPE OUT                                             
    output logic                                                bank_req_valid_o,
    input  logic                                                bank_req_ready_i,
    output BANK_REQ_TYPE                                        bank_req_o,
    // TAG_RAM RD                                               
    output logic [BANK_WAY_NUM-1:0]                             tram_cs_o,  //active low
    output logic [BANK_WAY_NUM-1:0]                             tram_wr_o,  //0:W, 1:R
    output logic [BANK_WAY_NUM-1:0] [BANK_SET_IDX_WIDTH-1:0]    tram_addr_o,
    // ITAG_RAM RD                                              
    output logic [BANK_WAY_NUM-1:0]                             iram_cs_o,
    output logic [BANK_WAY_NUM-1:0]                             iram_wr_o,
    output logic [BANK_WAY_NUM-1:0] [BANK_SET_IDX_WIDTH-1:0]    iram_addr_o,
    // ITAG_RAM RD                                              
    output logic [BANK_WAY_NUM-1:0]                             dram_cs_o,
    output logic [BANK_WAY_NUM-1:0]                             dram_wr_o,
    output logic [BANK_WAY_NUM-1:0] [BANK_SET_IDX_WIDTH-1:0]    dram_addr_o,
    // UTAG_RAM RD                                              
    output logic                                                uram_cs_o,
    output logic                                                uram_wr_o,
    output logic [BANK_SET_IDX_WIDTH-1:0]                       uram_addr_o,
    //
    input  logic                                                spare_in
);
//=== Declare ===
    logic                                                       req_is_lkp, req_is_upd, req_is_inv;

    logic                                                       req_valid;
    logic                                                       req_ready;
    BANK_REQ_TYPE                                               req;
    logic                                                       req_do;

//=== MainCode ===
//=== req decode
    assign req_valid        = bank_req_valid_i;
    assign req              = bank_req_i;
    assign bank_req_ready_o = req_ready;
    assign req_ready        = bank_req_ready_i;

    assign req_is_lkp       = req.typ==3'b001;
    assign req_is_upd       = req.typ==3'b010;
    assign req_is_inv       = req.typ==3'b100;

    assign req_do           = req_valid & req_ready;

//=== ram rd
    assign tram_cs_o   = req_do                                 ? {BANK_WAY_NUM{1'b0}} : {BANK_WAY_NUM{1'b1}};
    assign tram_wr_o   = {BANK_WAY_NUM{1'b1}};
    assign iram_cs_o   = (req_do & (req_is_lkp | req_is_inv))   ? {BANK_WAY_NUM{1'b0}} : {BANK_WAY_NUM{1'b1}};
    assign iram_wr_o   = {BANK_WAY_NUM{1'b1}};
    assign dram_cs_o   = (req_do & req_is_lkp)                  ? {BANK_WAY_NUM{1'b0}} : {BANK_WAY_NUM{1'b1}};
    assign dram_wr_o   = {BANK_WAY_NUM{1'b1}};

    assign uram_cs_o   = (req_do & req_is_upd) ? 1'b0 : 1'b1;
    assign uram_wr_o   = 1'b1;
genvar i;
generate
    for(i=0; i<BANK_WAY_NUM; i++) begin : ram_addr_gen
        assign tram_addr_o[i] = req_do ? (req_is_lkp ? req.lkp.bank_set_idx[BANK_SET_IDX_WIDTH-1:0] :
                                          req_is_upd ? req.upd.bank_set_idx[BANK_SET_IDX_WIDTH-1:0] :
                                          req_is_inv ? req.inv.bank_set_idx[BANK_SET_IDX_WIDTH-1:0] : 'd0
                                         ) : 'd0;
        assign iram_addr_o[i] = req_do ? (req_is_lkp ? req.lkp.bank_set_idx[BANK_SET_IDX_WIDTH-1:0] :
                                          req_is_inv ? req.inv.bank_set_idx[BANK_SET_IDX_WIDTH-1:0] : 'd0
                                         ) : 'd0;
        assign dram_addr_o[i] = req_do ? (req_is_lkp ? req.lkp.bank_set_idx[BANK_SET_IDX_WIDTH-1:0] : 'd0
                                         ) : 'd0;
    end
endgenerate
    assign uram_addr_o = req_do ? (req_is_upd ? req.upd.bank_set_idx[BANK_SET_IDX_WIDTH-1:0] : 'd0
                                  ) : 'd0;

//=== req pipe out
    always@(posedge clk or negedge rstn) begin
        if(~rstn) begin
            bank_req_valid_o <= 1'b0;
            bank_req_o       <= 'd0;
        end
        else begin
            if(bank_req_valid_o & ~bank_req_ready_i)
                bank_req_valid_o <= 1'b1;
            else begin
                if(req_do) begin
                    bank_req_valid_o <= 1'b1;
                    bank_req_o       <= req;
                end
                else begin
                    bank_req_valid_o <= 1'b0;
                end
            end
        end
    end


endmodule
