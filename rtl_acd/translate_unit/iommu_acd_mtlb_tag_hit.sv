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

module iommu_acd_mtlb_tag_hit #(
    parameter   BANK_TYPE       = 2'b00,
    parameter type          BANK_REQ_TYPE   = iommu_acd_pkg::bank_req_t,
    parameter type          MTLB_TAG_TYPE   = iommu_acd_pkg::mtlb_tag_t,
    parameter type          MTLB_ITAG_TYPE  = iommu_acd_pkg::mtlb_itag_t,
    parameter   SPARE_PARAM     = 1'b0
)(
    input  BANK_REQ_TYPE                    req_i,
    input  MTLB_TAG_TYPE                    tag_i,
    input  MTLB_ITAG_TYPE                   itag_i,
    input  logic                            csr_fctl_gxl_i,
    output logic                            tag_hit_o,
    output logic                            inv_hit_o,
    input  logic                            spare_in
);
//=== Declare
    logic                                   req_is_lkp, req_is_upd, req_is_inv;

    logic [63:12]                           iova_i;
    logic [23:0]                            device_id_i;
    logic [19:0]                            process_id_i;
    logic                                   process_id_valid_i;
    logic                                   is_translated_i;

    logic[21:12]                            vpn0_sv32;
    logic[31:22]                            vpn1_sv32;
    logic[21:12]                            vpn0_sv32x4;
    logic[33:22]                            vpn1_sv32x4;
    logic[20:12]                            vpn0_sv39;
    logic[29:21]                            vpn1_sv39;
    logic[38:30]                            vpn2_sv39;
    logic[20:12]                            vpn0_sv39x4;
    logic[29:21]                            vpn1_sv39x4;
    logic[40:30]                            vpn2_sv39x4;
    logic[20:12]                            vpn0_sv48;
    logic[29:21]                            vpn1_sv48;
    logic[38:30]                            vpn2_sv48;
    logic[47:39]                            vpn3_sv48;
    logic[20:12]                            vpn0_sv48x4;
    logic[29:21]                            vpn1_sv48x4;
    logic[38:30]                            vpn2_sv48x4;
    logic[49:39]                            vpn3_sv48x4;
    logic[20:12]                            vpn0_sv57;
    logic[29:21]                            vpn1_sv57;
    logic[38:30]                            vpn2_sv57;
    logic[47:39]                            vpn3_sv57;
    logic[56:48]                            vpn4_sv57;
    logic[20:12]                            vpn0_sv57x4;
    logic[29:21]                            vpn1_sv57x4;
    logic[38:30]                            vpn2_sv57x4;
    logic[47:39]                            vpn3_sv57x4;
    logic[58:48]                            vpn4_sv57x4;
    logic[63:57]                            vpn5_sv;
    logic[63:59]                            vpn5_svx4;

    logic                                   valid_i;
    logic [23:0]                            hit_tag_device_id;
    logic                                   hit_tag_process_id_valid;
    logic [19:0]                            hit_tag_process_id;
    logic                                   hit_tag_is_translated;
    logic [63:12]                           hit_tag_va;
    logic                                   content_n;

    logic                                   s1_bare;
    logic                                   s1_sv32;
    logic                                   s1_sv39;
    logic                                   s1_sv48;
    logic                                   s2_bare;
    logic                                   s2_sv32x4;
    logic                                   s2_sv39x4;
    logic                                   s2_sv48x4;

    logic                                   s1_2m, s1_1g, s1_512g, s2_2m, s2_1g, s2_512g;
    logic                                   is_2m;
    logic                                   is_ig;
    logic                                   is_512g;

    logic                                   tag_hit;

    logic device_id_hit, process_id_hit, translated_hit, vpn0_hit, vpn1_hit, vpn2_hit, vpn3_hit, vpn4_hit, va_hit;

    logic                                   inv_req_valid_i;

    logic [15:0]                            inv_tag_GSCID;
    logic [19:0]                            inv_tag_PSCID;
    logic [61:12]                           inv_tag_GPPN;
    logic                                   content_G;

    logic [63:12]                           inv_tag_gpa;
    logic [63:12]                           inv_tag_va;
    logic                                   inv_vpn0_hit;
    logic                                   inv_vpn1_hit;
    logic                                   inv_vpn2_hit;
    logic                                   inv_vpn3_hit;
    logic                                   inv_vpn4_hit;
    logic                                   addr_inv_hit;
    logic                                   inv_hit;

    logic [63:12]                           inv_addr_i     ;
    logic [21:12]                           inv_vpn0_sv32  ;
    logic [31:22]                           inv_vpn1_sv32  ;
    logic [21:12]                           inv_vpn0_sv32x4;
    logic [33:22]                           inv_vpn1_sv32x4;
    logic [20:12]                           inv_vpn0_sv39  ;
    logic [29:21]                           inv_vpn1_sv39  ;
    logic [38:30]                           inv_vpn2_sv39  ;
    logic [20:12]                           inv_vpn0_sv39x4;
    logic [29:21]                           inv_vpn1_sv39x4;
    logic [40:30]                           inv_vpn2_sv39x4;
    logic [20:12]                           inv_vpn0_sv48  ;
    logic [29:21]                           inv_vpn1_sv48  ;
    logic [38:30]                           inv_vpn2_sv48  ;
    logic [47:39]                           inv_vpn3_sv48  ;
    logic [20:12]                           inv_vpn0_sv48x4;
    logic [29:21]                           inv_vpn1_sv48x4;
    logic [38:30]                           inv_vpn2_sv48x4;
    logic [49:39]                           inv_vpn3_sv48x4;
    logic [20:12]                           inv_vpn0_sv57  ;
    logic [29:21]                           inv_vpn1_sv57  ;
    logic [38:30]                           inv_vpn2_sv57  ;
    logic [47:39]                           inv_vpn3_sv57  ;
    logic [56:48]                           inv_vpn4_sv57  ;
    logic [20:12]                           inv_vpn0_sv57x4;
    logic [29:21]                           inv_vpn1_sv57x4;
    logic [38:30]                           inv_vpn2_sv57x4;
    logic [47:39]                           inv_vpn3_sv57x4;
    logic [58:48]                           inv_vpn4_sv57x4;
    
    logic                                   inval_ddt_i       ;
    logic                                   inval_pdt_i       ;
    logic [19:0]                            inv_process_id_i  ;
    logic [23:0]                            inv_device_id_i   ;
    logic                                   inv_dv_i          ;
    logic                                   device_id_inv_hit ;
    logic                                   process_id_inv_hit;
    logic                                   vma_i             ;
    logic                                   gvma_i            ;
    logic                                   inv_av_i          ;
    logic [19:0]                            inv_pscid_i       ;
    logic                                   inv_pscv_i        ;
    logic [15:0]                            inv_gscid_i       ;
    logic                                   inv_gv_i          ;
    logic                                   gscid_inv_hit     ;
    logic                                   pscid_inv_hit     ;


//=== MainCode
    assign req_is_lkp       = req_i.typ==3'b001;
    assign req_is_upd       = req_i.typ==3'b010;
    assign req_is_inv       = req_i.typ==3'b100;

//=== VPN
    assign device_id_i        = req_is_lkp ? req_i.lkp.req.device_id        :
                                req_is_upd ? req_i.upd.req.device_id        : 'd0;
    assign process_id_i       = req_is_lkp ? req_i.lkp.req.process_id       :
                                req_is_upd ? req_i.upd.req.process_id       : 'd0;
    assign process_id_valid_i = req_is_lkp ? req_i.lkp.req.process_id_valid :
                                req_is_upd ? req_i.upd.req.process_id_valid : 'd0;
    assign is_translated_i    = req_is_lkp ? req_i.lkp.req.is_translated    :
                                req_is_upd ? req_i.upd.req.is_translated    : 'd0;
    assign iova_i             = req_is_lkp ? req_i.lkp.req.va               :
                                req_is_upd ? req_i.upd.req.va               : 'd0;

    assign vpn0_sv32   = iova_i[21:12];
    assign vpn1_sv32   = iova_i[31:22];
    assign vpn0_sv32x4 = iova_i[21:12];
    assign vpn1_sv32x4 = iova_i[33:22];
    assign vpn0_sv39   = iova_i[20:12];
    assign vpn1_sv39   = iova_i[29:21];
    assign vpn2_sv39   = iova_i[38:30];
    assign vpn0_sv39x4 = iova_i[20:12];
    assign vpn1_sv39x4 = iova_i[29:21];
    assign vpn2_sv39x4 = iova_i[40:30];
    assign vpn0_sv48   = iova_i[20:12];
    assign vpn1_sv48   = iova_i[29:21];
    assign vpn2_sv48   = iova_i[38:30];
    assign vpn3_sv48   = iova_i[47:39];
    assign vpn0_sv48x4 = iova_i[20:12];
    assign vpn1_sv48x4 = iova_i[29:21];
    assign vpn2_sv48x4 = iova_i[38:30];
    assign vpn3_sv48x4 = iova_i[49:39];
    assign vpn0_sv57   = iova_i[20:12];
    assign vpn1_sv57   = iova_i[29:21];
    assign vpn2_sv57   = iova_i[38:30];
    assign vpn3_sv57   = iova_i[47:39];
    assign vpn4_sv57   = iova_i[56:48];
    assign vpn0_sv57x4 = iova_i[20:12];
    assign vpn1_sv57x4 = iova_i[29:21];
    assign vpn2_sv57x4 = iova_i[38:30];
    assign vpn3_sv57x4 = iova_i[47:39];
    assign vpn4_sv57x4 = iova_i[58:48];
    assign vpn5_sv     = iova_i[63:57];
    assign vpn5_svx4   = iova_i[63:59];

//=== TAG
    assign valid_i                  = tag_i.valid;
    assign hit_tag_device_id        = tag_i.device_id;
    assign hit_tag_process_id_valid = tag_i.process_id_valid;
    assign hit_tag_process_id       = tag_i.process_id;
    assign hit_tag_is_translated    = tag_i.is_translated;
    assign hit_tag_va               = tag_i.va;
    assign content_n                = tag_i.N;

//=== bare
    assign s1_bare     = tag_i.S1MODE=='d0;
    assign s1_sv32     = tag_i.SXL      ? tag_i.S1MODE=='d8 : 1'b0;
    assign s1_sv39     = tag_i.SXL      ? 1'b0              : tag_i.S1MODE=='d8;
    assign s1_sv48     = tag_i.SXL      ? 1'b0              : tag_i.S1MODE=='d9;
    assign s1_sv57     = tag_i.SXL      ? 1'b0              : tag_i.S1MODE=='d10;
    assign s2_bare     = tag_i.S2MODE=='d0;
    assign s2_sv32x4   = csr_fctl_gxl_i ? tag_i.S2MODE=='d8 : 1'b0;
    assign s2_sv39x4   = csr_fctl_gxl_i ? 1'b0              : tag_i.S2MODE=='d8;
    assign s2_sv48x4   = csr_fctl_gxl_i ? 1'b0              : tag_i.S2MODE=='d9;
    assign s2_sv57x4   = csr_fctl_gxl_i ? 1'b0              : tag_i.S2MODE=='d10;

//=== size
    assign s1_2m       = tag_i.S1SIZE == 'b01;
    assign s2_2m       = tag_i.S2SIZE == 'b01;
    assign is_2m       = (~s1_bare & ~s2_bare) ? ((s2_2m & (s1_2m | s1_1g | s1_512g)) | (s1_2m & (s2_2m | s2_1g | s2_512g))) :
                                                 ((s2_2m & ~s2_bare) | (s1_2m & ~s1_bare));
    assign s1_1g       = tag_i.S1SIZE == 'b10;
    assign s2_1g       = tag_i.S2SIZE == 'b10;
    assign is_1g       = (~s1_bare & ~s2_bare) ? ((s2_1g & (s1_1g | s1_512g)) | (s1_1g & (s2_1g | s2_512g))) :
                                                 ((s2_1g & ~s2_bare) | (s1_1g & ~s1_bare));
    assign s1_512g     = tag_i.S1SIZE == 'b11;
    assign s2_512g     = tag_i.S2SIZE == 'b11;
    assign is_512g     = (~s1_bare & ~s2_bare) ? (s2_512g & s1_512g) :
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
    .valid_i                    (valid_i                    ),
    .hit_tag_device_id          (hit_tag_device_id          ),
    .hit_tag_process_id_valid   (hit_tag_process_id_valid   ),
    .hit_tag_process_id         (hit_tag_process_id         ),
    .hit_tag_is_translated      (hit_tag_is_translated      ),
    .hit_tag_va                 (hit_tag_va                 ),
    .content_n                  (content_n                  ),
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

//=== inv hit
//        assign inv_req_valid_i  = 1'b1;   
        assign inv_tag_GSCID    = itag_i.GSCID;
        assign inv_tag_PSCID    = itag_i.PSCID;
        assign inv_tag_GPPN     = itag_i.GPPN;
        assign content_G        = itag_i.G;

    iommu_acd_micro_tlb_inv_hit #(
    .INVALID_REQ_TYPE           (iommu_acd_pkg::INVALID_REQ_TYPE), // = logic,
    .SPARE_PARAM                (0                              )  // = 0
    ) U_inv_hit(
    .inv_req_valid_i                (1'b1                           ),
    .inv_req_i                      (req_i.inv.req                  ),
    .s1_bare                        (s1_bare                        ),
    .s1_sv32                        (s1_sv32                        ),
    .s1_sv39                        (s1_sv39                        ),
    .s1_sv48                        (s1_sv48                        ),
    .s1_sv57                        (s1_sv57                        ),
    .s2_bare                        (s2_bare                        ),
    .s2_sv32x4                      (s2_sv32x4                      ),
    .s2_sv39x4                      (s2_sv39x4                      ),
    .s2_sv48x4                      (s2_sv48x4                      ),
    .s2_sv57x4                      (s2_sv57x4                      ),
    .s1_2m                          (s1_2m                          ),
    .s2_2m                          (s2_2m                          ),
    .s1_1g                          (s1_1g                          ),
    .s2_1g                          (s2_1g                          ),
    .s1_512g                        (s1_512g                        ),
    .s2_512g                        (s2_512g                        ),
    .hit_tag_device_id              (hit_tag_device_id              ),
    .hit_tag_process_id             (hit_tag_process_id             ),
    .inv_tag_GSCID                  (inv_tag_GSCID                  ),
    .inv_tag_PSCID                  (inv_tag_PSCID                  ),
    .hit_tag_va                     (hit_tag_va                     ),
    .inv_tag_GPPN                   (inv_tag_GPPN                   ),
    .content_n                      (content_n                      ),
    .content_G                      (content_G                      ),
    .inv_hit                        (inv_hit                        ),
    .spare_in                       (1'b0                           ) 
    );

    assign tag_hit_o = tag_hit & (req_is_lkp | req_is_upd);
    assign inv_hit_o = inv_hit & req_is_inv;

endmodule
