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

module iommu_atd_ptc_mtlb_bank_match1 #(
    parameter   CACHE_TYPE                          = 0, // 0:S2PTC, 1:S1PTC
    parameter   BANK_TYPE                           = 3'b000,
    parameter type          INVALID_REQ_TYPE                    = iommu_atd_cache_pkg::INVALID_REQ_TYPE,
    parameter type          BANK_REQ_TYPE                       = iommu_atd_cache_pkg::s2ptc_bank_req_t,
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
    parameter   SPARE_PARAM                         = 0
)(                                                              
// IO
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
    // TAG PIPE OUT
    output logic [BANK_WAY_NUM-1:0]                             tag_valid_o,
    output logic [BANK_WAY_NUM-1:0]                             tag_hit_o,
    output MTLB_TAG_TYPE  [BANK_WAY_NUM-1:0]                    tag_o,
    output MTLB_ITAG_TYPE [BANK_WAY_NUM-1:0]                    itag_o,
    output MTLB_UTAG_TYPE                                       utag_o,
    output logic [BANK_WAY_NUM-1:0] [1:0]                       err_o,
    // RAM RDATA                                                
    input  logic [BANK_WAY_NUM-1:0]                             ram_valid_i,
    input  MTLB_TAG_TYPE  [BANK_WAY_NUM-1:0]                    tram_rdata_i,
    input  MTLB_ITAG_TYPE [BANK_WAY_NUM-1:0]                    iram_rdata_i,
    input  MTLB_UTAG_TYPE                                       uram_rdata_i,
    input  logic [BANK_WAY_NUM-1:0] [1:0]                       tram_rdata_err_i,
    input  logic [BANK_WAY_NUM-1:0] [1:0]                       iram_rdata_err_i,
    input  logic [BANK_WAY_NUM-1:0] [1:0]                       dram_rdata_err_i,
    //
    input  logic                                                csr_fctl_gxl_i,
    input  logic                                                multi_hit_check_i,
    output logic                                                multi_hit_fault_o,
    //
    input  logic                                                spare_in
);
//=== Declare ===
    logic                                                       req_is_lkp, req_is_upd, req_is_inv;

    logic                                                       req_valid;
    logic                                                       req_ready;
    BANK_REQ_TYPE                                               req;
    logic                                                       req_do;

    logic [BANK_WAY_NUM-1:0]                                    ram_valid;
    MTLB_TAG_TYPE  [BANK_WAY_NUM-1:0]                           tram_rdata;
    MTLB_ITAG_TYPE [BANK_WAY_NUM-1:0]                           iram_rdata;
    MTLB_UTAG_TYPE                                              uram_rdata;

    logic [BANK_WAY_NUM-1:0]                                    tag_hit;
    logic [BANK_WAY_NUM-1:0]                                    inv_hit;
    logic [BANK_WAY_NUM-1:0]                                    tag_hit_err_masked;
    logic [BANK_WAY_NUM-1:0]                                    inv_hit_err_masked;

    logic [BANK_WAY_NUM-1:0] [1:0]                              err_o_nxt;

//=== MainCode ===
    assign multi_hit_fault_o = 'd0;
//=== req decode
    assign req_valid        = bank_req_valid_i;
    assign req              = bank_req_i;
    assign bank_req_ready_o = req_ready;
    assign req_ready        = bank_req_ready_i;

    assign req_is_lkp       = req.typ==3'b001;
    assign req_is_upd       = req.typ==3'b010;
    assign req_is_inv       = req.typ==3'b100;

    assign req_do           = req_valid & req_ready;

//=== ram rd data in
    assign ram_valid        = ram_valid_i;
    assign tram_rdata       = tram_rdata_i;
    assign iram_rdata       = iram_rdata_i;
    assign uram_rdata       = uram_rdata_i;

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

//=== tag match
genvar i;
generate
    for(i=0; i<BANK_WAY_NUM; i++) begin : tag_match_gen
        iommu_atd_ptc_mtlb_tag_hit #(
        .CACHE_TYPE                 (CACHE_TYPE         ), // = 0, // 0:S2PTC, 1:S1PTC
        .BANK_TYPE                  (BANK_TYPE          ), // = 2'b00,
        .INVALID_REQ_TYPE           (INVALID_REQ_TYPE   ), // = iommu_atd_cache_pkg::INVALID_REQ_TYPE,
        .BANK_REQ_TYPE              (BANK_REQ_TYPE      ), // = iommu_atd_cache_pkg::s2ptc_bank_req_t.
        .MTLB_TAG_TYPE              (MTLB_TAG_TYPE      ), // = iommu_atd_cache_pkg::s2ptc_mtlb_tag_t,
        .MTLB_ITAG_TYPE             (MTLB_ITAG_TYPE     ), // = iommu_atd_cache_pkg::s2ptc_mtlb_itag_t,
        .SPARE_PARAM                (1'b0               )  // = 1'b0
        ) U_tag_hit(
        .req_i              (req                ),
        .tag_i              (tram_rdata      [i]),
        .itag_i             (iram_rdata      [i]),
        .tag_hit_o          (tag_hit         [i]),
        .inv_hit_o          (inv_hit         [i]),
        .csr_fctl_gxl       (csr_fctl_gxl_i     ),
        .spare_in           (1'b0               )
        );
        assign tag_hit_err_masked[i] = tag_hit[i] & (err_o_nxt[i]=='d0);
        assign inv_hit_err_masked[i] = inv_hit[i] & (err_o_nxt[i]=='d0);
    end
endgenerate

//=== tag pipe out
genvar k;
generate
    for(k=0; k<BANK_WAY_NUM; k++) begin : err_merge_gen
        assign err_o_nxt[k] = req_is_lkp ? (tram_rdata_err_i[k] | iram_rdata_err_i[k] | dram_rdata_err_i[k]) :
                              req_is_inv ? (tram_rdata_err_i[k] | iram_rdata_err_i[k]                      ) :
                              req_is_upd ? (tram_rdata_err_i[k]                                            ) :
                                           err_o[k];
    end
endgenerate

    always@(posedge clk or negedge rstn) begin
        if(~rstn) begin
            tag_valid_o <= 'd0;
            tag_hit_o   <= 'd0;
            tag_o       <= 'd0;
            itag_o      <= 'd0;
            utag_o      <= 'd0;
            err_o       <= 'd0;
        end
        else begin
            if(bank_req_valid_o & ~bank_req_ready_i)
                tag_valid_o <= tag_valid_o;
            else begin
                if(req_do) begin
                    tag_valid_o <= ram_valid;
                    tag_hit_o   <= (req_is_lkp | req_is_upd) ? tag_hit_err_masked :
                                    req_is_inv               ? inv_hit_err_masked : 'd0;
                    tag_o       <= tram_rdata;
                    itag_o      <= iram_rdata;
                    utag_o      <= uram_rdata;
                    err_o       <= err_o_nxt;
                end
                else begin
                    tag_valid_o <= 1'b0;
                end
            end
        end
    end


endmodule
