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

////////////////////////////////////////////////////////
// iommu_atd_ddtc_micro_tlb_entry
////////////////////////////////////////////////////////
module iommu_atd_dtc_micro_tlb_entry #(
// PARAM
    parameter               CACHE_TYPE                  = 0, // 0:DDTC, 1:PDTC
    parameter type          INVALID_REQ_TYPE            = iommu_atd_cache_pkg::INVALID_REQ_TYPE,
    parameter type          LOOKUP_REQ_TYPE             = iommu_atd_cache_pkg::ddtc_lookup_req_t,
    parameter type          LOOKUP_ACK_TYPE             = iommu_atd_cache_pkg::ddtc_lookup_ack_t,
    parameter type          UPDATE_REQ_TYPE             = iommu_atd_cache_pkg::ddtc_update_req_t,
    parameter type          TAG_TYPE                    = iommu_atd_cache_pkg::ddtc_microtlb_tag_t,
    parameter type          CONTENT_TYPE                = iommu_atd_cache_pkg::ddtc_microtlb_content_t,
    parameter type          INV_TAG_TYPE                = iommu_atd_cache_pkg::ddtc_microtlb_inv_tag_t,
    parameter               SPARE_PARAM                 = 0     
)(                                                      
// IO
    input  logic                                        clk                 ,
    input  logic                                        rstn                ,
    // LOOKUP                                           
    input  logic                                        lookup_req_valid_i  ,
    input  LOOKUP_REQ_TYPE                              lookup_req_i        ,
    output logic                                        lookup_ack_valid_o  ,
    input  logic                                        lookup_ack_ready_i  ,
    output LOOKUP_ACK_TYPE                              lookup_ack_o        ,
    // UPDATE                                           
    input  logic                                        update_req_valid_i  ,
    input  UPDATE_REQ_TYPE                              update_req_i        ,
    //output logic                                        update_do_o         ,
    // INV                                              
    input  logic                                        inv_req_valid_i     ,
    input  INVALID_REQ_TYPE                             inv_req_i           ,
    //                                                  
    output logic                                        valid_o             ,
    output TAG_TYPE                                     hit_tag_o           ,
    output INV_TAG_TYPE                                 inv_tag_o           ,
    output CONTENT_TYPE                                 content_o           ,
    input  logic                                        spare_i              
);                                                      
//=== Declare
    logic [23:0]                                        device_id_i;
    logic [19:0]                                        process_id_i;

    logic                                               valid;
    TAG_TYPE                                            hit_tag;
    INV_TAG_TYPE                                        inv_tag;
    CONTENT_TYPE                                        content;

    logic                                               tag_hit, inv_hit;

//=== Main Code 
//===
    assign valid_o                      = valid;
    assign hit_tag_o                    = hit_tag;
    assign inv_tag_o                    = inv_tag;
    assign content_o                    = content;

    assign device_id_i                  = lookup_req_i.device_id;

//=== LOOKUP
generate
    if(CACHE_TYPE==0) begin : ddtc_tag_hit_gen
        assign process_id_i = 'd0;
        iommu_atd_dtc_micro_tlb_tag_hit #(
        .CACHE_TYPE (CACHE_TYPE                 )
        ) u_tag_hit(
        .device_id_i                (device_id_i                ),
        .process_id_i               (20'd0                      ),
        .valid_i                    (valid_o                    ),
        .hit_tag_device_id          (hit_tag.device_id          ),
        .hit_tag_process_id         (20'd0                      ),
        .content_lvl                (content.lvl                ),
        .tag_hit                    (tag_hit                    )
        );
    end
    else begin : pdtc_tag_hit_gen
        assign process_id_i = lookup_req_i.process_id;
        iommu_atd_dtc_micro_tlb_tag_hit #(
        .CACHE_TYPE (CACHE_TYPE                 )
        ) u_tag_hit(
        .device_id_i                (device_id_i                ),
        .process_id_i               (process_id_i               ),
        .valid_i                    (valid_o                    ),
        .hit_tag_device_id          (hit_tag.device_id          ),
        .hit_tag_process_id         (hit_tag.process_id         ),
        .content_lvl                (content.lvl                ),
        .tag_hit                    (tag_hit                    )
        );
    end
endgenerate

generate
    if(CACHE_TYPE==0) begin : ddtc_lookup_ack_o_gen
        always@(posedge clk or negedge rstn) begin
            if(~rstn) begin
                lookup_ack_valid_o  <= 1'b0;
                lookup_ack_o        <= 'd0;
            end
            else begin
                if(lookup_ack_valid_o & ~lookup_ack_ready_i)
                    lookup_ack_valid_o <= 1'b1;
                else begin
                    if(lookup_req_valid_i)
                        lookup_ack_valid_o <= 1'b1;
                    else
                        lookup_ack_valid_o <= 1'b0;
                end
        
                if(lookup_req_valid_i) begin
                    lookup_ack_o.idx                <= lookup_req_i.idx        ;
                    lookup_ack_o.lvl                <= content.lvl             ;
                    lookup_ack_o.hit                <= tag_hit                 ;
                    lookup_ack_o.prefetched         <= 1'b0                    ;
                    lookup_ack_o.msi_addr_pattern   <= content.msi_addr_pattern;
                    lookup_ack_o.msi_addr_mask      <= content.msi_addr_mask   ;
                    lookup_ack_o.msipip_mode        <= content.msipip_mode     ;
                    lookup_ack_o.msipip_ppn         <= content.msipip_ppn      ;
                    lookup_ack_o.fsc_mode           <= content.fsc_mode        ;
                    lookup_ack_o.fsc_ppn            <= content.fsc_ppn         ;
                    lookup_ack_o.PSCID              <= content.PSCID           ;
                    lookup_ack_o.S2MODE             <= content.S2MODE          ;
                    lookup_ack_o.GSCID              <= content.GSCID           ;
                    lookup_ack_o.S2PPN              <= content.S2PPN           ;
                    lookup_ack_o.SXL                <= content.SXL             ;
                    lookup_ack_o.SBE                <= content.SBE             ;
                    lookup_ack_o.DPE                <= content.DPE             ;
                    lookup_ack_o.SADE               <= content.SADE            ;
                    lookup_ack_o.GADE               <= content.GADE            ;
                    lookup_ack_o.PRPR               <= content.PRPR            ;
                    lookup_ack_o.PDTV               <= content.PDTV            ;
                    lookup_ack_o.DTF                <= content.DTF             ;
                    lookup_ack_o.T2GPA              <= content.T2GPA           ;
                    lookup_ack_o.EN_PRI             <= content.EN_PRI          ;
                    lookup_ack_o.EN_ATS             <= content.EN_ATS          ;
                    lookup_ack_o.V                  <= content.V               ;
                end
            end
        end
    end
    else begin : pdtc_lookup_ack_o_gen
        always@(posedge clk or negedge rstn) begin
            if(~rstn) begin
                lookup_ack_valid_o  <= 1'b0;
                lookup_ack_o        <= 'd0;
            end
            else begin
                if(lookup_ack_valid_o & ~lookup_ack_ready_i)
                    lookup_ack_valid_o <= 1'b1;
                else begin
                    if(lookup_req_valid_i)
                        lookup_ack_valid_o <= 1'b1;
                    else
                        lookup_ack_valid_o <= 1'b0;
                end
        
                if(lookup_req_valid_i) begin
                    lookup_ack_o.idx                <= lookup_req_i.idx        ;
                    lookup_ack_o.lvl                <= content.lvl             ;
                    lookup_ack_o.hit                <= tag_hit                 ;
                    lookup_ack_o.prefetched         <= 1'b0                    ;
                    lookup_ack_o.fsc_mode           <= content.fsc_mode        ;
                    lookup_ack_o.fsc_ppn            <= content.fsc_ppn         ;
                    lookup_ack_o.PSCID              <= content.PSCID           ;
                    lookup_ack_o.SUM                <= content.SUM             ;
                    lookup_ack_o.ENS                <= content.ENS             ;
                    lookup_ack_o.V                  <= content.V               ;
                end
            end
        end
    end
endgenerate

//=== UPDATE & INV
generate
    if(CACHE_TYPE==0) begin : ddtc_inv_hit_gen
        iommu_atd_dtc_micro_tlb_inv_hit #(
        .CACHE_TYPE                 (CACHE_TYPE                 ), // = 0, // 0:DDTC, 1:PDTC
        .INVALID_REQ_TYPE           (INVALID_REQ_TYPE           ), // = iommu_atd_cache_pkg::INVVALID_REQ_TYPE,
        .SPARE_PARAM                (0                          )  // = 0,
        ) U_inv_hit(
        .inv_req_valid_i            (inv_req_valid_i    ),
        .inv_req_i                  (inv_req_i          ),
        .hit_tag_device_id          (hit_tag.device_id  ),
        .hit_tag_process_id         (20'd0                ),
        .content_lvl                (content.lvl        ),
        .inv_hit                    (inv_hit            ),
        .spare_in                   (1'b0               )
        );
    end
    else begin : pdtc_inv_hit_gen
        iommu_atd_dtc_micro_tlb_inv_hit #(
        .CACHE_TYPE                 (CACHE_TYPE                 ), // = 0, // 0:DDTC, 1:PDTC
        .INVALID_REQ_TYPE           (INVALID_REQ_TYPE           ), // = iommu_atd_cache_pkg::INVVALID_REQ_TYPE,
        .SPARE_PARAM                (0                          )  // = 0,
        ) U_inv_hit(
        .inv_req_valid_i            (inv_req_valid_i    ),
        .inv_req_i                  (inv_req_i          ),
        .hit_tag_device_id          (hit_tag.device_id  ),
        .hit_tag_process_id         (hit_tag.process_id ),
        .content_lvl                (content.lvl        ),
        .inv_hit                    (inv_hit            ),
        .spare_in                   (1'b0               )
        );
    end
endgenerate

//===
generate
    if(CACHE_TYPE==0) begin : ddtc_inv_upd_gen
        always@(posedge clk or negedge rstn) begin
            if(~rstn) begin
                valid   <= 1'b0;
                hit_tag <= 'd0;
                inv_tag <= 'd0;
                content <= 'd0;
            end
            else begin
                if(inv_hit)
                    valid <= 1'b0;
                else if(update_req_valid_i)
                    valid <= 1'b1;
        
                if(update_req_valid_i) begin
                    hit_tag.device_id       <= update_req_i.device_id       ;
                    hit_tag.prefetched      <= 1'b0                         ;
                    inv_tag.rsv             <= 'd0                          ;
                    content.lvl             <= update_req_i.lvl             ;
                    content.msi_addr_pattern<= update_req_i.msi_addr_pattern;
                    content.msi_addr_mask   <= update_req_i.msi_addr_mask   ;
                    content.msipip_mode     <= update_req_i.msipip_mode     ;
                    content.msipip_ppn      <= update_req_i.msipip_ppn      ;
                    content.fsc_mode        <= update_req_i.fsc_mode        ;
                    content.fsc_ppn         <= update_req_i.fsc_ppn         ;
                    content.PSCID           <= update_req_i.PSCID           ;
                    content.S2MODE          <= update_req_i.S2MODE          ;
                    content.GSCID           <= update_req_i.GSCID           ;
                    content.S2PPN           <= update_req_i.S2PPN           ;
                    content.SXL             <= update_req_i.SXL             ;
                    content.SBE             <= update_req_i.SBE             ;
                    content.DPE             <= update_req_i.DPE             ;
                    content.SADE            <= update_req_i.SADE            ;
                    content.GADE            <= update_req_i.GADE            ;
                    content.PRPR            <= update_req_i.PRPR            ;
                    content.PDTV            <= update_req_i.PDTV            ;
                    content.DTF             <= update_req_i.DTF             ;
                    content.T2GPA           <= update_req_i.T2GPA           ;
                    content.EN_PRI          <= update_req_i.EN_PRI          ;
                    content.EN_ATS          <= update_req_i.EN_ATS          ;
                    content.V               <= update_req_i.V               ;
                end
            end
        end
    end
    else begin : pdtc_inv_upd_gen
        always@(posedge clk or negedge rstn) begin
            if(~rstn) begin
                valid   <= 1'b0;
                hit_tag <= 'd0;
                inv_tag <= 'd0;
                content <= 'd0;
            end
            else begin
                if(inv_hit)
                    valid <= 1'b0;
                else if(update_req_valid_i)
                    valid <= 1'b1;
        
                if(update_req_valid_i) begin
                    hit_tag.device_id       <= update_req_i.device_id       ;
                    hit_tag.process_id      <= update_req_i.process_id      ;
                    hit_tag.prefetched      <= 1'b0                         ;
                    inv_tag.rsv             <= 'd0                          ;
                    content.lvl             <= update_req_i.lvl             ;
                    content.fsc_mode        <= update_req_i.fsc_mode        ;
                    content.fsc_ppn         <= update_req_i.fsc_ppn         ;
                    content.PSCID           <= update_req_i.PSCID           ;
                    content.SUM             <= update_req_i.SUM             ;
                    content.ENS             <= update_req_i.ENS             ;
                    content.V               <= update_req_i.V               ;
                end
            end
        end
    end
endgenerate
endmodule
