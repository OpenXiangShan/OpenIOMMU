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

////////////////////////////////////////////////////////////
// iommu_atd_ptc_micro_tlb_entry
////////////////////////////////////////////////////////////
module iommu_atd_ptc_micro_tlb_entry #(
// PARAM
    parameter   CACHE_TYPE                  = 0, // 0:S2PTC, 1:S1PTC
    parameter type          INVALID_REQ_TYPE            = iommu_atd_cache_pkg::INVALID_REQ_TYPE,
    parameter type          LOOKUP_REQ_TYPE             = iommu_atd_cache_pkg::s2ptc_lookup_req_t,
    parameter type          LOOKUP_ACK_TYPE             = iommu_atd_cache_pkg::s2ptc_lookup_ack_t,
    parameter type          UPDATE_REQ_TYPE             = iommu_atd_cache_pkg::s2ptc_update_req_t,
    parameter type          TAG_TYPE                    = iommu_atd_cache_pkg::s2ptc_microtlb_tag_t,
    parameter type          CONTENT_TYPE                = iommu_atd_cache_pkg::s2ptc_microtlb_content_t,
    parameter type          INV_TAG_TYPE                = iommu_atd_cache_pkg::s2ptc_microtlb_inv_tag_t,
    parameter   SPARE_PARAM                 = 0     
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
    //
    input  logic                                        csr_fctl_gxl_i      ,
    input  logic                                        spare_i              
);
//=== Declare ===
    logic                                               gv_i;
    logic [15:0]                                        gscid_i;
    logic [19:0]                                        pscid_i;
    logic [63:12]                                       addr_i;

    logic                                               valid;
    TAG_TYPE                                            hit_tag;
    INV_TAG_TYPE                                        inv_tag;
    CONTENT_TYPE                                        content;

    logic                                               tag_hit, inv_hit;

//=== Main Code ===
//===
    assign valid_o                      = valid;
    assign hit_tag_o                    = hit_tag;
    assign inv_tag_o                    = inv_tag;
    assign content_o                    = content;

generate
    if(CACHE_TYPE=='d0) begin : s2ptc_gv_i_gen
        assign gv_i = 1'b1;
    end
    else begin : s1ptc_gv_i_gen
        assign gv_i = lookup_req_i.gv;
    end
endgenerate

    assign gscid_i                      = lookup_req_i.gscid;
    assign addr_i                       = lookup_req_i.addr;

//=== LOOKUP
generate
    if(CACHE_TYPE==0) begin : s2ptc_tag_hit_gen
        assign pscid_i = 'd0;
        iommu_atd_ptc_micro_tlb_tag_hit #(
        .CACHE_TYPE (CACHE_TYPE                 )
        ) U_tag_hit(
        .gv_i                       (gv_i                       ),
        .gscid_i                    (gscid_i                    ),
        .pscid_i                    (pscid_i                    ),
        .addr_i                     (addr_i                     ),
        .valid_i                    (valid_o                    ),
        .hit_tag_gv                 (1'b1                       ),
        .hit_tag_gscid              (hit_tag.gscid              ),
        .hit_tag_pscid              (20'd0                      ),
        .hit_tag_addr               (hit_tag.addr               ),
        .hit_tag_sxl                (1'b0                       ),
        .csr_gxl                    (csr_fctl_gxl_i             ),
        .content_lvl                (content.lvl                ),
        .content_n                  (content.N                  ),
        .tag_hit                    (tag_hit                    )

        );
    end
    else begin : s1ptc_tag_hit_gen
        assign pscid_i = lookup_req_i.pscid;
        iommu_atd_ptc_micro_tlb_tag_hit #(
        .CACHE_TYPE (CACHE_TYPE                 )
        ) U_tag_hit(
        .gv_i                       (gv_i                       ),
        .gscid_i                    (gscid_i                    ),
        .pscid_i                    (pscid_i                    ),
        .addr_i                     (addr_i                     ),
        .valid_i                    (valid_o                    ),
        .hit_tag_gv                 (hit_tag.gv                 ),
        .hit_tag_gscid              (hit_tag.gscid              ),
        .hit_tag_pscid              (hit_tag.pscid              ),
        .hit_tag_addr               (hit_tag.addr               ),
        .hit_tag_sxl                (hit_tag.sxl                ),
        .csr_gxl                    (csr_fctl_gxl_i             ),
        .content_lvl                (content.lvl                ),
        .content_n                  (content.N                  ),
        .tag_hit                    (tag_hit                    )
        );
    end
endgenerate

generate
    if(CACHE_TYPE==0) begin : s2ptc_lookup_ack_o_gen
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
                    lookup_ack_o.idx                <= lookup_req_i.idx ;
                    lookup_ack_o.lvl                <= content.lvl      ;
                    lookup_ack_o.hit                <= tag_hit          ;
                    lookup_ack_o.prefetched         <= 1'b0             ;
                    lookup_ack_o.pte_position       <= content.lvl=='d0 ? lookup_req_i.addr[15:12] :
                                                       content.lvl=='d1 ? (csr_fctl_gxl_i ? {{1'b0, lookup_req_i.addr[24:22]}} : {1'b0, lookup_req_i.addr[23:21]}) :
                                                       content.lvl=='d2 ? {1'b0, lookup_req_i.addr[32:30]} :
                                                       content.lvl=='d3 ? {1'b0, lookup_req_i.addr[41:39]} :
                                                       content.lvl=='d4 ? {1'b0, lookup_req_i.addr[50:48]} : 4'd0;
                    lookup_ack_o.N                  <= content.N        ;
                    lookup_ack_o.PBMT               <= content.PBMT     ;
                    lookup_ack_o.D                  <= content.D        ;
                    lookup_ack_o.A                  <= content.A        ;
                    lookup_ack_o.PPN                <= content.PPN      ;
                    lookup_ack_o.PERM               <= content.PERM     ;
                    lookup_ack_o.V                  <= content.V        ;
                end
            end
        end
    end
    else begin : s1ptc_lookup_ack_o_gen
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
                    lookup_ack_o.idx                <= lookup_req_i.idx ;
                    lookup_ack_o.lvl                <= content.lvl      ;
                    lookup_ack_o.hit                <= tag_hit          ;
                    lookup_ack_o.prefetched         <= 1'b0             ;
                    lookup_ack_o.pte_position       <= content.lvl=='d0 ? lookup_req_i.addr[15:12] :
                                                       content.lvl=='d1 ? (hit_tag.sxl==1'b1 ? {1'b0, lookup_req_i.addr[24:22]} : {1'b0, lookup_req_i.addr[23:21]}) :
                                                       content.lvl=='d2 ? {1'b0, lookup_req_i.addr[32:30]} :
                                                       content.lvl=='d3 ? {1'b0, lookup_req_i.addr[41:39]} :
                                                       content.lvl=='d4 ? {1'b0, lookup_req_i.addr[50:48]} : 4'd0;
                    lookup_ack_o.N                  <= content.N        ;
                    lookup_ack_o.PBMT               <= content.PBMT     ;
                    lookup_ack_o.D                  <= content.D        ;
                    lookup_ack_o.A                  <= content.A        ;
                    lookup_ack_o.PPN                <= content.PPN      ;
                    lookup_ack_o.PERM               <= content.PERM     ;
                    lookup_ack_o.V                  <= content.V        ;
                end
            end
        end
    end
endgenerate

//=== UPDATE & INV
generate
    if(CACHE_TYPE==0) begin : s2ptc_inv_hit_gen
        iommu_atd_ptc_micro_tlb_inv_hit #(
        .CACHE_TYPE                 (CACHE_TYPE                 ), // = 0, // 0:DDTC, 1:PDTC
        .INVALID_REQ_TYPE           (INVALID_REQ_TYPE           ), // = iommu_atd_cache_pkg::INVVALID_REQ_TYPE,
        .SPARE_PARAM                (0                          )  // = 0,
        ) U_inv_hit(
        .inv_req_valid_i            (inv_req_valid_i    ),
        .inv_req_i                  (inv_req_i          ),
        .hit_tag_gv                 (1'b1               ),
        .hit_tag_gscid              (hit_tag.gscid      ),
        .hit_tag_pscid              (20'd0              ),
        .hit_tag_addr               (hit_tag.addr       ),
        .hit_tag_sxl                (1'b0               ),
        .csr_gxl                    (csr_fctl_gxl_i     ),
        .content_lvl                (content.lvl        ),
        .content_g                  (1'b0               ),
        .content_leaf               (content.PERM[0] | content.PERM[2]),
        .content_n                  (content.N          ),
        .inv_hit                    (inv_hit            ),
        .spare_in                   (1'b0               )
        );
    end
    else begin : s1ptc_inv_hit_gen
        iommu_atd_ptc_micro_tlb_inv_hit #(
        .CACHE_TYPE                 (CACHE_TYPE                 ), // = 0, // 0:DDTC, 1:PDTC
        .INVALID_REQ_TYPE           (INVALID_REQ_TYPE           ), // = iommu_atd_cache_pkg::INVVALID_REQ_TYPE,
        .SPARE_PARAM                (0                          )  // = 0,
        ) U_inv_hit(
        .inv_req_valid_i            (inv_req_valid_i    ),
        .inv_req_i                  (inv_req_i          ),
        .hit_tag_gv                 (hit_tag.gv         ),
        .hit_tag_gscid              (hit_tag.gscid      ),
        .hit_tag_pscid              (hit_tag.pscid      ),
        .hit_tag_addr               (hit_tag.addr       ),
        .hit_tag_sxl                (hit_tag.sxl        ),
        .csr_gxl                    (csr_fctl_gxl_i     ),
        .content_lvl                (content.lvl        ),
        .content_n                  (content.N          ),
        .content_g                  (content.PERM[4]    ),
        .content_leaf               (content.PERM[0] | content.PERM[2]),
        .inv_hit                    (inv_hit            ),
        .spare_in                   (1'b0               )
        );
    end
endgenerate

//===
generate
    if(CACHE_TYPE==0) begin : s2ptc_inv_upd_gen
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
                    hit_tag.prefetched      <= 1'b0                 ;
                    hit_tag.addr            <= update_req_i.addr    ;
                    hit_tag.gscid           <= update_req_i.gscid   ;
                    inv_tag.rsv             <= 'd0                  ;
                    content.lvl             <= update_req_i.lvl     ;
                    content.N               <= update_req_i.N       ;
                    content.PBMT            <= update_req_i.PBMT    ;
                    content.D               <= update_req_i.D       ;
                    content.A               <= update_req_i.A       ;
                    content.PPN             <= update_req_i.PPN     ;
                    content.PERM            <= update_req_i.PERM    ;
                    content.V               <= update_req_i.V       ;
                end
            end
        end
    end
    else begin : s1ptc_inv_upd_gen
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
                    hit_tag.prefetched      <= 1'b0                 ;
                    hit_tag.addr            <= update_req_i.addr    ;
                    hit_tag.gscid           <= update_req_i.gscid   ;
                    hit_tag.pscid           <= update_req_i.pscid   ;
                    hit_tag.sxl             <= update_req_i.sxl     ;
                    hit_tag.gv              <= update_req_i.gv      ;
                    inv_tag.rsv             <= 'd0                  ;
                    content.lvl             <= update_req_i.lvl     ;
                    content.N               <= update_req_i.N       ;
                    content.PBMT            <= update_req_i.PBMT    ;
                    content.D               <= update_req_i.D       ;
                    content.A               <= update_req_i.A       ;
                    content.PPN             <= update_req_i.PPN     ;
                    content.PERM            <= update_req_i.PERM    ;
                    content.V               <= update_req_i.V       ;
                end
            end
        end
    end
endgenerate


endmodule
