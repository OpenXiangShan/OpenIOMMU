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

module iommu_atd_dtc_mtlb_bank_ack3 #(
    parameter  CACHE_TYPE                          = 0, // 0:DDTC, 1:PDTC
    parameter  BANK_TYPE                           = 2'b00,
    parameter type          BANK_REQ_TYPE                       = iommu_atd_cache_pkg::ddtc_bank_req_t,
    parameter type          INVALID_REQ_TYPE                    = iommu_atd_cache_pkg::INVALID_REQ_TYPE,
    parameter type          LOOKUP_REQ_TYPE                     = iommu_atd_cache_pkg::ddtc_lookup_req_t,
    parameter type          LOOKUP_ACK_TYPE                     = iommu_atd_cache_pkg::ddtc_lookup_ack_t,
    parameter type          UPDATE_REQ_TYPE                     = iommu_atd_cache_pkg::ddtc_update_req_t,
    parameter type          BANK_LKP_REQ_TYPE                   = iommu_atd_cache_pkg::ddtc_bank_lkp_req_t,
    parameter type          BANK_LKP_ACK_TYPE                   = iommu_atd_cache_pkg::ddtc_bank_lkp_ack_t,
    parameter type          BANK_UPD_REQ_TYPE                   = iommu_atd_cache_pkg::ddtc_bank_upd_req_t,
    parameter type          BANK_UPD_ACK_TYPE                   = iommu_atd_cache_pkg::ddtc_bank_upd_ack_t,
    parameter type          BANK_INV_REQ_TYPE                   = iommu_atd_cache_pkg::ddtc_bank_inv_req_t,
    parameter type          BANK_INV_ACK_TYPE                   = iommu_atd_cache_pkg::ddtc_bank_inv_ack_t,
    parameter  CABIN_LKP_IDX_WIDTH                 = iommu_atd_cache_pkg::DDTC_CABIN_LKP_IDX_WIDTH,
    parameter  CABIN_UPD_IDX_WIDTH                 = iommu_atd_cache_pkg::DDTC_CABIN_UPD_IDX_WIDTH,
    parameter  CABIN_INV_IDX_WIDTH                 = iommu_atd_cache_pkg::DDTC_CABIN_INV_IDX_WIDTH,
    parameter  BANK_IDX_WIDTH                      = iommu_atd_cache_pkg::DDTC_MAX_BANK_IDX_WIDTH,
    parameter  BANK_SET_IDX_WIDTH                  = iommu_atd_cache_pkg::DDTC_MAX_BANK_SET_IDX_WIDTH,
    parameter  BANK_WAY_IDX_WIDTH                  = iommu_atd_cache_pkg::DDTC_MAX_BANK_WAY_IDX_WIDTH,
    parameter  CABIN_LKP_NUM                       = 2**CABIN_LKP_IDX_WIDTH,
    parameter  CABIN_UPD_NUM                       = 2**CABIN_UPD_IDX_WIDTH,
    parameter  CABIN_INV_NUM                       = 2**CABIN_INV_IDX_WIDTH,
    parameter  BANK_NUM                            = 2**BANK_IDX_WIDTH,
    parameter  BANK_SET_NUM                        = 2**BANK_SET_IDX_WIDTH,
    parameter  BANK_WAY_NUM                        = 2**BANK_WAY_IDX_WIDTH,
    parameter type          MTLB_TAG_TYPE                       = iommu_atd_cache_pkg::ddtc_mtlb_tag_t,
    parameter type          MTLB_ITAG_TYPE                      = iommu_atd_cache_pkg::ddtc_mtlb_itag_t,
    parameter type          MTLB_UTAG_TYPE                      = iommu_atd_cache_pkg::ddtc_mtlb_utag_t,
    parameter type          MTLB_DAT_TYPE                       = iommu_atd_cache_pkg::ddtc_mtlb_dat_t_l,
    parameter  SPARE_PARAM                         = 0
)(                                                              
// IO
    input  logic                                                clk,
    input  logic                                                rstn,
    // REQ INPUT
    input  logic                                                bank_req_valid_i,
    output logic                                                bank_req_ready_o,
    input  BANK_REQ_TYPE                                        bank_req_i,
    // TAG INPUT
    input  logic                                                tag_valid_i,
    input  logic                                                tag_hit_i,
    input  MTLB_TAG_TYPE                                        tag_i,
    input  MTLB_ITAG_TYPE                                       itag_i,
    // RAM RDATA                                                
    input  logic [BANK_WAY_NUM-1:0]                             ram_valid_i,
    input  MTLB_DAT_TYPE  [BANK_WAY_NUM-1:0]                    dram_rdata_i,
    // LOOKUP ACK
    output logic [CABIN_LKP_NUM-1:0]                            lkp_ack_valid_o,
    output BANK_LKP_ACK_TYPE [CABIN_LKP_NUM-1:0]                lkp_ack_o,
    // UPDATE ACK                                               
    output logic [CABIN_UPD_NUM-1:0]                            upd_ack_valid_o,
    output BANK_UPD_ACK_TYPE [CABIN_UPD_NUM-1:0]                upd_ack_o,
    // INVALID ACK                                              
    output logic [CABIN_INV_NUM-1:0]                            inv_ack_valid_o,
    output BANK_INV_ACK_TYPE [CABIN_INV_NUM-1:0]                inv_ack_o,
    //
    input  logic                                                spare_in
);
//=== Declare
    logic                                                       req_is_lkp, req_is_upd, req_is_inv;

    logic                                                       req_valid;
    logic                                                       req_ready;
    BANK_REQ_TYPE                                               req;

    logic                                                       lkp_ack_valid;
    BANK_LKP_ACK_TYPE                                           lkp_ack;
    logic                                                       upd_ack_valid;
    BANK_UPD_ACK_TYPE                                           upd_ack;
    logic                                                       inv_ack_valid;
    BANK_INV_ACK_TYPE                                           inv_ack;

    MTLB_DAT_TYPE                                               dram_rdata_muxed;

    logic [CABIN_LKP_NUM-1:0]                                   req_lidx;
    logic [CABIN_UPD_NUM-1:0]                                   req_uidx;
    logic [CABIN_INV_NUM-1:0]                                   req_iidx;




//=== MainCode
//=== req decode
    assign req_valid        = bank_req_valid_i;
    assign req              = bank_req_i;
    assign bank_req_ready_o = req_ready;
    assign req_ready        = 1'b1;

    assign req_is_lkp       = req.typ==3'b001;
    assign req_is_upd       = req.typ==3'b010;
    assign req_is_inv       = req.typ==3'b100;

    assign req_do           = req_valid & req_ready;


//=== LKP ACK
    always@(*) begin
        dram_rdata_muxed = 'd0;
        for(int unsigned dr=0; dr<BANK_WAY_NUM; dr++) begin
            if(ram_valid_i[dr])
                dram_rdata_muxed = dram_rdata_i[dr];
        end
    end

generate
    if(BANK_TYPE=='d0) begin: l0_lkp_ack_gen
        if(CACHE_TYPE==0) begin : ddtc_lkp_ack_gen
            always@(posedge clk or negedge rstn) begin
                if(~rstn) begin
                    lkp_ack_valid <= 1'b0;
                    lkp_ack       <= 'd0;
                    req_lidx      <= 'd0;
                end
                else begin
                    if(bank_req_valid_i & req_is_lkp) begin
                        lkp_ack_valid               <= 1'b1                             ;
                        req_lidx                    <= req.lidx                         ;
                        lkp_ack.hit                 <= tag_hit_i                        ;
                        lkp_ack.ack.idx             <= {1'b0, req.lkp.req.idx}          ;
                        lkp_ack.ack.lvl             <= 2'(BANK_TYPE)                    ;
                        lkp_ack.ack.prefetched      <= tag_i.prefetched                 ;
                        lkp_ack.ack.device_id       <= tag_i.device_id                  ;
                        lkp_ack.ack.msi_addr_pattern<= dram_rdata_muxed.msi_addr_pattern;
                        lkp_ack.ack.msi_addr_mask   <= dram_rdata_muxed.msi_addr_mask   ;
                        lkp_ack.ack.msipip_mode     <= dram_rdata_muxed.msipip_mode     ;
                        lkp_ack.ack.msipip_ppn      <= dram_rdata_muxed.msipip_ppn      ;
                        lkp_ack.ack.fsc_mode        <= dram_rdata_muxed.fsc_mode        ;
                        lkp_ack.ack.fsc_ppn         <= dram_rdata_muxed.fsc_ppn         ;
                        lkp_ack.ack.PSCID           <= dram_rdata_muxed.PSCID           ;
                        lkp_ack.ack.S2MODE          <= dram_rdata_muxed.S2MODE          ;
                        lkp_ack.ack.GSCID           <= dram_rdata_muxed.GSCID           ;
                        lkp_ack.ack.S2PPN           <= dram_rdata_muxed.S2PPN           ;
                        lkp_ack.ack.SXL             <= dram_rdata_muxed.SXL             ;
                        lkp_ack.ack.SBE             <= dram_rdata_muxed.SBE             ;
                        lkp_ack.ack.DPE             <= dram_rdata_muxed.DPE             ;
                        lkp_ack.ack.SADE            <= dram_rdata_muxed.SADE            ;
                        lkp_ack.ack.GADE            <= dram_rdata_muxed.GADE            ;
                        lkp_ack.ack.PRPR            <= dram_rdata_muxed.PRPR            ;
                        lkp_ack.ack.PDTV            <= dram_rdata_muxed.PDTV            ;
                        lkp_ack.ack.DTF             <= dram_rdata_muxed.DTF             ;
                        lkp_ack.ack.T2GPA           <= dram_rdata_muxed.T2GPA           ;
                        lkp_ack.ack.EN_PRI          <= dram_rdata_muxed.EN_PRI          ;
                        lkp_ack.ack.EN_ATS          <= dram_rdata_muxed.EN_ATS          ;
                        lkp_ack.ack.V               <= dram_rdata_muxed.V               ;
                    end
                    else begin
                        lkp_ack_valid                 <= 1'b0;
                    end
                end
            end
        end
        else begin : pdtc_lkp_ack_gen
            always@(posedge clk or negedge rstn) begin
                if(~rstn) begin
                    lkp_ack_valid <= 1'b0;
                    lkp_ack       <= 'd0;
                    req_lidx      <= 'd0;
                end
                else begin
                    if(bank_req_valid_i & req_is_lkp) begin
                        lkp_ack_valid               <= 1'b1                             ;
                        req_lidx                    <= req.lidx                         ;
                        lkp_ack.hit                 <= tag_hit_i                        ;
                        lkp_ack.ack.idx             <= {1'b0, req.lkp.req.idx}          ;
                        lkp_ack.ack.lvl             <= 2'(BANK_TYPE)                    ;
                        lkp_ack.ack.prefetched      <= tag_i.prefetched                 ;
                        lkp_ack.ack.device_id       <= tag_i.device_id                  ;
                        lkp_ack.ack.process_id      <= tag_i.process_id                 ;
                        lkp_ack.ack.fsc_mode        <= dram_rdata_muxed.fsc_mode        ;
                        lkp_ack.ack.fsc_ppn         <= dram_rdata_muxed.fsc_ppn         ;
                        lkp_ack.ack.PSCID           <= dram_rdata_muxed.PSCID           ;
                        lkp_ack.ack.SUM             <= dram_rdata_muxed.SUM             ;
                        lkp_ack.ack.ENS             <= dram_rdata_muxed.ENS             ;
                        lkp_ack.ack.V               <= dram_rdata_muxed.V               ;
                    end
                    else begin
                        lkp_ack_valid                 <= 1'b0;
                    end
                end
            end
        end
    end
    else begin : nonl0_lkp_ack_gen
        if(CACHE_TYPE==0) begin : ddtc_lkp_ack_gen
            always@(posedge clk or negedge rstn) begin
                if(~rstn) begin
                    lkp_ack_valid <= 1'b0;
                    lkp_ack       <= 'd0;
                    req_lidx      <= 'd0;
                end
                else begin
                    if(bank_req_valid_i & req_is_lkp) begin
                        lkp_ack_valid               <= 1'b1            ;
                        req_lidx                    <= req.lidx        ;
                        lkp_ack.hit                 <= tag_hit_i       ;
                        lkp_ack.ack.idx             <= {1'b0, req.lkp.req.idx} ;
                        lkp_ack.ack.lvl             <= 2'(BANK_TYPE)   ;
                        lkp_ack.ack.prefetched      <= tag_i.prefetched;
                        lkp_ack.ack.device_id       <= tag_i.device_id ;
                        lkp_ack.ack.msi_addr_pattern<= 'd0;
                        lkp_ack.ack.msi_addr_mask   <= 'd0;
                        lkp_ack.ack.msipip_mode     <= 'd0;
                        lkp_ack.ack.msipip_ppn      <= 'd0;
                        lkp_ack.ack.fsc_mode        <= 'd0;
                        lkp_ack.ack.fsc_ppn         <= dram_rdata_muxed.fsc_ppn;
                        lkp_ack.ack.PSCID           <= 'd0;
                        lkp_ack.ack.S2MODE          <= 'd0;
                        lkp_ack.ack.GSCID           <= 'd0;
                        lkp_ack.ack.S2PPN           <= 'd0;
                        lkp_ack.ack.SXL             <= 'd0;
                        lkp_ack.ack.SBE             <= 'd0;
                        lkp_ack.ack.DPE             <= 'd0;
                        lkp_ack.ack.SADE            <= 'd0;
                        lkp_ack.ack.GADE            <= 'd0;
                        lkp_ack.ack.PRPR            <= 'd0;
                        lkp_ack.ack.PDTV            <= 'd0;
                        lkp_ack.ack.DTF             <= 'd0;
                        lkp_ack.ack.T2GPA           <= 'd0;
                        lkp_ack.ack.EN_PRI          <= 'd0;
                        lkp_ack.ack.EN_ATS          <= 'd0;
                        lkp_ack.ack.V               <= dram_rdata_muxed.V;
                    end
                    else begin
                        lkp_ack_valid                 <= 1'b0;
                    end
                end
            end
        end
        else begin : pdtc_lkp_ack_gen
            always@(posedge clk or negedge rstn) begin
                if(~rstn) begin
                    lkp_ack_valid <= 1'b0;
                    lkp_ack       <= 'd0;
                    req_lidx      <= 'd0;
                end
                else begin
                    if(bank_req_valid_i & req_is_lkp) begin
                        lkp_ack_valid               <= 1'b1            ;
                        req_lidx                    <= req.lidx        ;
                        lkp_ack.hit                 <= tag_hit_i       ;
                        lkp_ack.ack.idx             <= {1'b0, req.lkp.req.idx} ;
                        lkp_ack.ack.lvl             <= 2'(BANK_TYPE)   ;
                        lkp_ack.ack.prefetched      <= tag_i.prefetched;
                        lkp_ack.ack.device_id       <= tag_i.device_id ;
                        lkp_ack.ack.process_id      <= tag_i.process_id;
                        lkp_ack.ack.fsc_mode        <= 'd0;
                        lkp_ack.ack.fsc_ppn         <= dram_rdata_muxed.fsc_ppn;
                        lkp_ack.ack.PSCID           <= 'd0;
                        lkp_ack.ack.SUM             <= 'd0;
                        lkp_ack.ack.ENS             <= 'd0;
                        lkp_ack.ack.V               <= dram_rdata_muxed.V;
                    end
                    else begin
                        lkp_ack_valid                 <= 1'b0;
                    end
                end
            end
        end
    end
endgenerate

genvar la;
generate
    for(la=0; la<CABIN_LKP_NUM; la++) begin : lkp_ack_dmux_gen
        assign lkp_ack_valid_o[la] = req_lidx[la] & lkp_ack_valid;
        assign lkp_ack_o[la]       = lkp_ack;
    end
endgenerate


//=== UPD ACK
    always@(posedge clk or negedge rstn) begin
        if(~rstn) begin
            upd_ack_valid <= 1'b0;
            upd_ack       <= 'd0;
            req_uidx      <= 'd0;
        end
        else begin
            if(bank_req_valid_i & req_is_upd) begin
                upd_ack_valid <= 1'b1;
                req_uidx      <= req.uidx;
                upd_ack.ack   <= 'd0;
            end
            else begin
                upd_ack_valid <= 1'b0;
            end
        end
    end

genvar ua;
generate
    for(ua=0; ua<CABIN_UPD_NUM; ua++) begin : upd_ack_dmux_gen
        assign upd_ack_valid_o[ua] = req_uidx[ua] & upd_ack_valid;
        assign upd_ack_o[ua]       = upd_ack;
    end
endgenerate


//=== INV ACK
    always@(posedge clk or negedge rstn) begin
        if(~rstn) begin
            inv_ack_valid <= 1'b0;
            inv_ack       <= 'd0;
            req_iidx      <= 'd0;
        end
        else begin
            if(bank_req_valid_i & req_is_inv) begin
                inv_ack_valid <= 1'b1;
                req_iidx      <= req.iidx;
                inv_ack.ack   <= 'd0;
            end
            else begin
                inv_ack_valid <= 1'b0;
            end
        end
    end

genvar ia;
generate
    for(ia=0; ia<CABIN_INV_NUM; ia++) begin : inv_ack_dmux_gen
        assign inv_ack_valid_o[ia] = req_iidx[ia] & inv_ack_valid;
        assign inv_ack_o[ia]       = inv_ack;
    end
endgenerate





endmodule
