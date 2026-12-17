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
// iommu_acd_micro_tlb_entry
////////////////////////////////////////////////////////
module iommu_acd_micro_tlb_entry #(
    parameter type          INVALID_REQ_TYPE            = iommu_acd_pkg::INVALID_REQ_TYPE,
    parameter type          LOOKUP_REQ_TYPE             = iommu_acd_pkg::lookup_req_t,
    parameter type          LOOKUP_ACK_TYPE             = iommu_acd_pkg::lookup_ack_t,
    parameter type          UPDATE_REQ_TYPE             = iommu_acd_pkg::update_req_t,
    parameter type          TAG_TYPE                    = iommu_acd_pkg::microtlb_tag_t,
    parameter type          CONTENT_TYPE                = iommu_acd_pkg::microtlb_content_t,
    parameter type          INV_TAG_TYPE                = iommu_acd_pkg::microtlb_inv_tag_t,
    parameter  SPARE_PARAM                 = 0     
)(                                                                                                    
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
    input  logic                                        csr_fctl_gxl_i      ,
    output logic                                        valid_o             ,
    output TAG_TYPE                                     hit_tag_o           ,
    output INV_TAG_TYPE                                 inv_tag_o           ,
    output CONTENT_TYPE                                 content_o           ,
    input  logic                                        spare_i                                                              
);                                                      
//=== Declare                                     
    logic [63:12]                                       iova_i;
    logic [23:0]                                        device_id_i;
    logic [19:0]                                        process_id_i;
    logic                                               process_id_valid_i;
    logic                                               is_translated_i;

    logic                                               valid;
    TAG_TYPE                                            hit_tag;
    INV_TAG_TYPE                                        inv_tag;
    CONTENT_TYPE                                        content;
                                                        
    logic                                               device_id_hit;
    logic                                               process_id_hit;
    logic                                               translated_hit;
    logic                                               va_hit;
    logic                                               vpn0_hit;
    logic                                               vpn1_hit;
    logic                                               vpn2_hit;
    logic                                               vpn3_hit;
    logic                                               vpn4_hit;
    logic                                               tag_hit;
                                                        
    logic [21:12]                                       vpn0_sv32;
    logic [31:22]                                       vpn1_sv32;
    logic [21:12]                                       vpn0_sv32x4;
    logic [33:22]                                       vpn1_sv32x4;
    logic [33:12]                                       ppn_sv32;
                                                        
    logic [20:12]                                       vpn0_sv39;
    logic [29:21]                                       vpn1_sv39;
    logic [38:30]                                       vpn2_sv39;
    logic [20:12]                                       vpn0_sv39x4;
    logic [29:21]                                       vpn1_sv39x4;
    logic [40:30]                                       vpn2_sv39x4;
    logic [55:12]                                       ppn_sv39;
                                                        
    logic [20:12]                                       vpn0_sv48;
    logic [29:21]                                       vpn1_sv48;
    logic [38:30]                                       vpn2_sv48;
    logic [47:39]                                       vpn3_sv48;
    logic [20:12]                                       vpn0_sv48x4;
    logic [29:21]                                       vpn1_sv48x4;
    logic [38:30]                                       vpn2_sv48x4;
    logic [49:39]                                       vpn3_sv48x4;
    logic [55:12]                                       ppn_sv48;
                                                        
    logic [20:12]                                       vpn0_sv57;
    logic [29:21]                                       vpn1_sv57;
    logic [38:30]                                       vpn2_sv57;
    logic [47:39]                                       vpn3_sv57;
    logic [56:48]                                       vpn4_sv57;
    logic [20:12]                                       vpn0_sv57x4;
    logic [29:21]                                       vpn1_sv57x4;
    logic [38:30]                                       vpn2_sv57x4;
    logic [47:39]                                       vpn3_sv57x4;
    logic [58:48]                                       vpn4_sv57x4;
    logic [55:12]                                       ppn_sv57;

    logic [63:57]                                       vpn5_sv;
    logic [63:59]                                       vpn5_svx4;
                                                        
    logic                                               s1_bare;
    logic                                               s1_sv32;
    logic                                               s1_sv39;
    logic                                               s1_sv48;
    logic                                               s1_sv57;
    logic                                               s2_bare;
    logic                                               s2_sv32x4;
    logic                                               s2_sv39x4;
    logic                                               s2_sv48x4;
    logic                                               s2_sv57x4;
    logic                                               s1_2m;
    logic                                               s2_2m;
    logic                                               is_2m;
    logic                                               s1_1g;
    logic                                               s2_1g;
    logic                                               is_1g;
    logic                                               s1_512g;
    logic                                               s2_512g;
    logic                                               is_512g;
                                                        
    logic                                               vma_i;
    logic                                               gvma_i;
    logic [63:12]                                       inv_addr_i;
    logic                                               inv_av_i;
    logic [19:0]                                        inv_pscid_i;
    logic                                               inv_pscv_i;
    logic [15:0]                                        inv_gscid_i;
    logic                                               inv_gv_i;
                                                        
    logic                                               inval_ddt_i;
    logic                                               inval_pdt_i;
    logic [19:0]                                        inv_process_id_i;
    logic [23:0]                                        inv_device_id_i;
    logic                                               inv_dv_i;
                                                        
    logic [63:12]                                       inv_tag_gpa;
                                                        
    logic [21:12]                                       inv_vpn0_sv32;
    logic [31:22]                                       inv_vpn1_sv32;
    logic [21:12]                                       inv_vpn0_sv32x4;
    logic [33:22]                                       inv_vpn1_sv32x4;
                                                        
    logic [20:12]                                       inv_vpn0_sv39;
    logic [29:21]                                       inv_vpn1_sv39;
    logic [38:30]                                       inv_vpn2_sv39;
    logic [20:12]                                       inv_vpn0_sv39x4;
    logic [29:21]                                       inv_vpn1_sv39x4;
    logic [40:30]                                       inv_vpn2_sv39x4;
                                                        
    logic [20:12]                                       inv_vpn0_sv48;
    logic [29:21]                                       inv_vpn1_sv48;
    logic [38:30]                                       inv_vpn2_sv48;
    logic [47:39]                                       inv_vpn3_sv48;
    logic [20:12]                                       inv_vpn0_sv48x4;
    logic [29:21]                                       inv_vpn1_sv48x4;
    logic [38:30]                                       inv_vpn2_sv48x4;
    logic [49:39]                                       inv_vpn3_sv48x4;
                                                        
    logic [20:12]                                       inv_vpn0_sv57;
    logic [29:21]                                       inv_vpn1_sv57;
    logic [38:30]                                       inv_vpn2_sv57;
    logic [47:39]                                       inv_vpn3_sv57;
    logic [56:48]                                       inv_vpn4_sv57;
    logic [20:12]                                       inv_vpn0_sv57x4;
    logic [29:21]                                       inv_vpn1_sv57x4;
    logic [38:30]                                       inv_vpn2_sv57x4;
    logic [47:39]                                       inv_vpn3_sv57x4;
    logic [58:48]                                       inv_vpn4_sv57x4;
                                                        
    logic                                               inv_device_id_hit;
    logic                                               inv_process_id_hit;
                                                        
    logic                                               inv_pscid_hit;
    logic                                               inv_gscid_hit;
    logic                                               inv_addr_hit;
    logic                                               inv_vpn0_hit;
    logic                                               inv_vpn1_hit;
    logic                                               inv_vpn2_hit;
    logic                                               inv_vpn3_hit;
    logic                                               inv_vpn4_hit;
                                                        
    logic                                               update_req_valid;

//=== Main Code
//===
    assign valid_o                      = valid;
    assign hit_tag_o                    = hit_tag;
    assign inv_tag_o                    = inv_tag;
    assign content_o                    = content;

    assign device_id_i                  = lookup_req_i.device_id;
    assign process_id_i                 = lookup_req_i.process_id;
    assign process_id_valid_i           = lookup_req_i.process_id_valid;
    assign is_translated_i              = lookup_req_i.is_translated;
                                        
    assign iova_i                       = lookup_req_i.va;
    assign vpn0_sv32                    = iova_i[21:12];
    assign vpn1_sv32                    = iova_i[31:22];
    assign vpn0_sv32x4                  = iova_i[21:12];
    assign vpn1_sv32x4                  = iova_i[33:22];
    assign vpn0_sv39                    = iova_i[20:12];
    assign vpn1_sv39                    = iova_i[29:21];
    assign vpn2_sv39                    = iova_i[38:30];
    assign vpn0_sv39x4                  = iova_i[20:12];
    assign vpn1_sv39x4                  = iova_i[29:21];
    assign vpn2_sv39x4                  = iova_i[40:30];
    assign vpn0_sv48                    = iova_i[20:12];
    assign vpn1_sv48                    = iova_i[29:21];
    assign vpn2_sv48                    = iova_i[38:30];
    assign vpn3_sv48                    = iova_i[47:39];
    assign vpn0_sv48x4                  = iova_i[20:12];
    assign vpn1_sv48x4                  = iova_i[29:21];
    assign vpn2_sv48x4                  = iova_i[38:30];
    assign vpn3_sv48x4                  = iova_i[49:39];
    assign vpn0_sv57                    = iova_i[20:12];
    assign vpn1_sv57                    = iova_i[29:21];
    assign vpn2_sv57                    = iova_i[38:30];
    assign vpn3_sv57                    = iova_i[47:39];
    assign vpn4_sv57                    = iova_i[56:48];
    assign vpn0_sv57x4                  = iova_i[20:12];
    assign vpn1_sv57x4                  = iova_i[29:21];
    assign vpn2_sv57x4                  = iova_i[38:30];
    assign vpn3_sv57x4                  = iova_i[47:39];
    assign vpn4_sv57x4                  = iova_i[58:48];
    assign vpn5_sv                      = iova_i[63:57];
    assign vpn5_svx4                    = iova_i[63:59];
                                        
    assign s1_bare                      = content.S1MODE=='d0;
    assign s1_sv32                      = content.SXL ? content.S1MODE=='d8 : 1'b0;
    assign s1_sv39                      = content.SXL ? 1'b0                : content.S1MODE=='d8;
    assign s1_sv48                      = content.SXL ? 1'b0                : content.S1MODE=='d9;
    assign s1_sv57                      = content.SXL ? 1'b0                : content.S1MODE=='d10;
    assign s2_bare                      = content.S2MODE=='d0;
    assign s2_sv32x4                    = csr_fctl_gxl_i ? content.S2MODE=='d8 : 1'b0;
    assign s2_sv39x4                    = csr_fctl_gxl_i ? 1'b0                : content.S2MODE=='d8;
    assign s2_sv48x4                    = csr_fctl_gxl_i ? 1'b0                : content.S2MODE=='d9;
    assign s2_sv57x4                    = csr_fctl_gxl_i ? 1'b0                : content.S2MODE=='d10;
    assign s1_2m                        = content.S1SIZE == 'b01;
    assign s2_2m                        = content.S2SIZE == 'b01;
    assign is_2m                        = (~s1_bare & ~s2_bare) ? ((s2_2m & (s1_2m | s1_1g | s1_512g)) | (s1_2m & (s2_2m | s2_1g | s2_512g))) :
                                                                  ((s2_2m & ~s2_bare) | (s1_2m & ~s1_bare));
    assign s1_1g                        = content.S1SIZE == 'b10;
    assign s2_1g                        = content.S2SIZE == 'b10;
    assign is_1g                        = (~s1_bare & ~s2_bare) ? ((s2_1g & (s1_1g | s1_512g)) | (s1_1g & (s2_1g | s2_512g))) :
                                                                  ((s2_1g & ~s2_bare) | (s1_1g & ~s1_bare));
    assign s1_512g                      = content.S1SIZE == 'b11;
    assign s2_512g                      = content.S2SIZE == 'b11;
    assign is_512g                      = (~s1_bare & ~s2_bare) ? (s2_512g & s1_512g) :
                                                                  ((s2_512g & ~s2_bare) | (s1_512g & ~s1_bare));

    iommu_acd_micro_tlb_tag_hit U_tag_hit(
    .vpn0_sv32                  (vpn0_sv32                  ),
    .vpn1_sv32                  (vpn1_sv32                  ),
    .vpn0_sv32x4                (vpn0_sv32x4                ),
    .vpn1_sv32x4                (vpn1_sv32x4                ),
    .vpn0_sv39                  (vpn0_sv39                  ),
    .vpn1_sv39                  (vpn1_sv39                  ),
    .vpn2_sv39                  (vpn2_sv39                  ),
    .vpn0_sv39x4                (vpn0_sv39x4                ),
    .vpn1_sv39x4                (vpn1_sv39x4                ),
    .vpn2_sv39x4                (vpn2_sv39x4                ),
    .vpn0_sv48                  (vpn0_sv48                  ),
    .vpn1_sv48                  (vpn1_sv48                  ),
    .vpn2_sv48                  (vpn2_sv48                  ),
    .vpn3_sv48                  (vpn3_sv48                  ),
    .vpn0_sv48x4                (vpn0_sv48x4                ),
    .vpn1_sv48x4                (vpn1_sv48x4                ),
    .vpn2_sv48x4                (vpn2_sv48x4                ),
    .vpn3_sv48x4                (vpn3_sv48x4                ),
    .vpn0_sv57                  (vpn0_sv57                  ),
    .vpn1_sv57                  (vpn1_sv57                  ),
    .vpn2_sv57                  (vpn2_sv57                  ),
    .vpn3_sv57                  (vpn3_sv57                  ),
    .vpn4_sv57                  (vpn4_sv57                  ),
    .vpn0_sv57x4                (vpn0_sv57x4                ),
    .vpn1_sv57x4                (vpn1_sv57x4                ),
    .vpn2_sv57x4                (vpn2_sv57x4                ),
    .vpn3_sv57x4                (vpn3_sv57x4                ),
    .vpn4_sv57x4                (vpn4_sv57x4                ),
    .vpn5_sv                    (vpn5_sv                    ),
    .vpn5_svx4                  (vpn5_svx4                  ),
    .device_id_i                (device_id_i                ),
    .process_id_valid_i         (process_id_valid_i         ),
    .process_id_i               (process_id_i               ),
    .is_translated_i            (is_translated_i            ),
    .valid_i                    (valid_o                    ),
    .hit_tag_device_id          (hit_tag.device_id          ),
    .hit_tag_process_id_valid   (hit_tag.process_id_valid   ),
    .hit_tag_process_id         (hit_tag.process_id         ),
    .hit_tag_is_translated      (hit_tag.is_translated      ),
    .hit_tag_va                 (hit_tag.va                 ),
    .content_n                  (content.N                  ),
    .s1_bare                    (s1_bare                    ),
    .s1_sv32                    (s1_sv32                    ),
    .s1_sv39                    (s1_sv39                    ),
    .s1_sv48                    (s1_sv48                    ),
    .s2_bare                    (s2_bare                    ),
    .s2_sv32x4                  (s2_sv32x4                  ),
    .s2_sv39x4                  (s2_sv39x4                  ),
    .s2_sv48x4                  (s2_sv48x4                  ),
    .is_2m                      (is_2m                      ),
    .is_1g                      (is_1g                      ),
    .is_512g                    (is_512g                    ),
    .tag_hit                    (tag_hit                    ) 
    );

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
                lookup_ack_o.idx        <= lookup_req_i.idx ;
                lookup_ack_o.hit        <= tag_hit          ;
                lookup_ack_o.PBMT       <= content.PBMT     ;
                lookup_ack_o.GPPN       <= inv_tag.GPPN     ;
                lookup_ack_o.ENATS      <= content.ENATS    ;
                lookup_ack_o.T2GPA      <= content.T2GPA    ;
                lookup_ack_o.DTF        <= content.DTF      ;
                lookup_ack_o.PDTV       <= content.PDTV     ;
                lookup_ack_o.DPE        <= content.DPE      ;
                lookup_ack_o.SXL        <= content.SXL      ;
                lookup_ack_o.ENS        <= content.ENS      ;
                lookup_ack_o.SUM        <= content.SUM      ;
                lookup_ack_o.S1_D       <= content.S1_D     ;
                lookup_ack_o.S2_D       <= content.S2_D     ;
                lookup_ack_o.SADE       <= content.SADE     ;
                lookup_ack_o.GADE       <= content.GADE     ;
                lookup_ack_o.N          <= content.N        ;
                lookup_ack_o.S1_PERM    <= content.S1_PERM  ;       // G U X W R
                lookup_ack_o.S2_PERM    <= content.S2_PERM  ;       // G U X W R
                lookup_ack_o.S1SIZE     <= content.S1SIZE   ;       // 00:4K; 01:2M; 10:1G; 11:512G
                lookup_ack_o.S2SIZE     <= content.S2SIZE   ;       // 
                lookup_ack_o.S1MODE     <= content.S1MODE   ;
                lookup_ack_o.S2MODE     <= content.S2MODE   ;
                lookup_ack_o.PDTMODE    <= content.PDTMODE  ;
                lookup_ack_o.GSCID      <= inv_tag.GSCID    ;
                lookup_ack_o.PSCID      <= inv_tag.PSCID    ;
                lookup_ack_o.PPN        <= content.PPN      ;       // no svnapot ppn[15:12] handle in tlb_cache, which is done in tlb_queue
            end
        end
    end

//=== UPDATE & INV
    iommu_acd_micro_tlb_inv_hit #(
    .INVALID_REQ_TYPE           (INVALID_REQ_TYPE           ), // = logic,
    .SPARE_PARAM                (0                          ) // = 0,
    ) U_inv_hit(
    .inv_req_valid_i            (inv_req_valid_i    ),
    .inv_req_i                  (inv_req_i          ),
    .s1_bare                    (s1_bare            ),
    .s1_sv32                    (s1_sv32            ),
    .s1_sv39                    (s1_sv39            ),
    .s1_sv48                    (s1_sv48            ),
    .s1_sv57                    (s1_sv57            ),
    .s2_bare                    (s2_bare            ),
    .s2_sv32x4                  (s2_sv32x4          ),
    .s2_sv39x4                  (s2_sv39x4          ),
    .s2_sv48x4                  (s2_sv48x4          ),
    .s2_sv57x4                  (s2_sv57x4          ),
    .s1_2m                      (s1_2m              ),
    .s2_2m                      (s2_2m              ),
    .s1_1g                      (s1_1g              ),
    .s2_1g                      (s2_1g              ),
    .s1_512g                    (s1_512g            ),
    .s2_512g                    (s2_512g            ),
    .hit_tag_device_id          (hit_tag.device_id  ),
    .hit_tag_process_id         (hit_tag.process_id ),
    .inv_tag_GSCID              (inv_tag.GSCID      ),
    .inv_tag_PSCID              (inv_tag.PSCID      ),
    .hit_tag_va                 (hit_tag.va         ),
    .inv_tag_GPPN               (inv_tag.GPPN       ),
    .content_n                  (content.N          ),
    .content_G                  (content.S1_PERM[4] ),
    .inv_hit                    (inv_hit            ),
    .spare_in                   (1'b0               )
    );

    //===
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
                hit_tag.is_translated   <= update_req_i.is_translated   ;
                hit_tag.process_id_valid<= update_req_i.process_id_valid;
                hit_tag.process_id      <= update_req_i.process_id      ;
                hit_tag.device_id       <= update_req_i.device_id       ;
                hit_tag.va              <= update_req_i.va              ;
                content.PBMT            <= update_req_i.PBMT            ;
                inv_tag.GPPN            <= update_req_i.GPPN            ;
                inv_tag.PSCID           <= update_req_i.PSCID           ;
                inv_tag.GSCID           <= update_req_i.GSCID           ;
                content.ENATS           <= update_req_i.ENATS           ;
                content.T2GPA           <= update_req_i.T2GPA           ;
                content.DTF             <= update_req_i.DTF             ;
                content.PDTV            <= update_req_i.PDTV            ;
                content.DPE             <= update_req_i.DPE             ;
                content.SXL             <= update_req_i.SXL             ;
                content.ENS             <= update_req_i.ENS             ;
                content.SUM             <= update_req_i.SUM             ;
                content.S1_D            <= update_req_i.S1_D            ;
                content.S2_D            <= update_req_i.S2_D            ;
                content.SADE            <= update_req_i.SADE            ;
                content.GADE            <= update_req_i.GADE            ;
                content.N               <= update_req_i.N               ;
                content.S1_PERM         <= update_req_i.S1_PERM         ;        // G U X W R
                content.S2_PERM         <= update_req_i.S2_PERM         ;        // G U X W R
                content.S1SIZE          <= update_req_i.S1SIZE          ;
                content.S2SIZE          <= update_req_i.S2SIZE          ;
                content.S1MODE          <= update_req_i.S1MODE          ;
                content.S2MODE          <= update_req_i.S2MODE          ;
                content.PDTMODE         <= update_req_i.PDTMODE         ;
                content.PPN             <= update_req_i.PPN             ;
            end
        end
    end

endmodule
