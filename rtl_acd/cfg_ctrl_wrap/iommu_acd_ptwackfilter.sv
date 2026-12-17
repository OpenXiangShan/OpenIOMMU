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

module iommu_acd_ptwackfilter #(
    parameter type          PTW_REQ_TYPE                = iommu_acd_pkg::PTW_REQ_TYPE,
    parameter type          PTW_ACK_TYPE                = iommu_acd_pkg::PTW_ACK_TYPE,
    parameter   INV_IDX_WIDTH               = iommu_acd_pkg::INV_IDX_WIDTH,
    parameter   INV_INFLY_NUM               = 2**INV_IDX_WIDTH,
    parameter type          INVALID_REQ_TYPE            = iommu_acd_pkg::INVALID_REQ_TYPE,
    parameter   SPARE_PARAM                 = 0
)(

    input  logic                                        clk,
    input  logic                                        rstn,
    // PTW ACK
    input  logic                                        ptw_ack_valid_i,
    input  PTW_ACK_TYPE                                 ptw_ack_i,
    input  PTW_REQ_TYPE                                 ptw_req_i,
    // INV REQ
    input  logic [INV_INFLY_NUM-1:0]                    inv_req_valid_i,
    input  INVALID_REQ_TYPE [INV_INFLY_NUM-1:0]         inv_req_i,
    // PTW ACK OUT
    output logic                                        ptw_ack_valid_o,
    output PTW_ACK_TYPE                                 ptw_ack_o,
    //
    input  logic                                        csr_fctl_gxl_i,
    //
    input  logic                                        spare_in
);
//=== Declare
    logic [INV_INFLY_NUM-1:0]                           inv_hit;
    logic                                               translate_fail, translate_deny, translate_succ, translate_ncah;

//=== MainCode
    assign translate_fail = (ptw_ack_i.opcode==2'b10);
    assign translate_deny = (ptw_ack_i.opcode==2'b01);
    assign translate_succ = (ptw_ack_i.opcode==2'b00);
    assign translate_ncah = (ptw_ack_i.opcode==2'b11);

    always@(posedge clk or negedge rstn) begin
        if(~rstn) begin
            ptw_ack_valid_o <= 1'b0;
            ptw_ack_o       <= 'd0;
        end
        else begin
            if(ptw_ack_valid_i) begin
                if(translate_fail | translate_ncah) begin   // FAIL or NON-CACHE, just bypss ptw_ack out
                    ptw_ack_valid_o <= 1'b1;
                    ptw_ack_o       <= ptw_ack_i;
                end
                else begin                                  // check if inv hit
                    if(|inv_hit) begin
                        ptw_ack_valid_o <= 1'b1;
                        ptw_ack_o.idx       <= ptw_ack_i.idx    ;
                        ptw_ack_o.opcode    <= {1'b1, ptw_ack_i.opcode[1:0]}; // if inv hit, change to NON-CACHE type
                        ptw_ack_o.MRIF      <= ptw_ack_i.MRIF   ;
                        ptw_ack_o.PBMT      <= ptw_ack_i.PBMT   ;
                        ptw_ack_o.GPPN      <= ptw_ack_i.GPPN   ;
                        ptw_ack_o.ENATS     <= ptw_ack_i.ENATS  ;
                        ptw_ack_o.T2GPA     <= ptw_ack_i.T2GPA  ;
                        ptw_ack_o.DTF       <= ptw_ack_i.DTF    ;
                        ptw_ack_o.PDTV      <= ptw_ack_i.PDTV   ;
                        ptw_ack_o.DPE       <= ptw_ack_i.DPE    ;
                        ptw_ack_o.SXL       <= ptw_ack_i.SXL    ;
                        ptw_ack_o.ENS       <= ptw_ack_i.ENS    ;
                        ptw_ack_o.SUM       <= ptw_ack_i.SUM    ;
                        ptw_ack_o.S1_D      <= ptw_ack_i.S1_D   ;
                        ptw_ack_o.S2_D      <= ptw_ack_i.S2_D   ;
                        ptw_ack_o.SADE      <= ptw_ack_i.SADE   ;
                        ptw_ack_o.GADE      <= ptw_ack_i.GADE   ;
                        ptw_ack_o.N         <= ptw_ack_i.N      ;
//                        ptw_ack_o.S1_PERM_D <= ptw_ack_i.S1_PERM_D;
//                        ptw_ack_o.S1_PERM_A <= ptw_ack_i.S1_PERM_A;
                        ptw_ack_o.S1_PERM   <= ptw_ack_i.S1_PERM;
//                        ptw_ack_o.S2_PERM_D <= ptw_ack_i.S2_PERM_D;
//                        ptw_ack_o.S2_PERM_A <= ptw_ack_i.S2_PERM_A;
                        ptw_ack_o.S2_PERM   <= ptw_ack_i.S2_PERM;
                        ptw_ack_o.S1SIZE    <= ptw_ack_i.S1SIZE ;
                        ptw_ack_o.S2SIZE    <= ptw_ack_i.S2SIZE ;
                        ptw_ack_o.S1MODE    <= ptw_ack_i.S1MODE ;
                        ptw_ack_o.S2MODE    <= ptw_ack_i.S2MODE ;
                        ptw_ack_o.PDTMODE   <= ptw_ack_i.PDTMODE;
                        ptw_ack_o.GSCID     <= ptw_ack_i.GSCID  ;
                        ptw_ack_o.PSCID     <= ptw_ack_i.PSCID  ;
                        ptw_ack_o.PPN       <= ptw_ack_i.PPN    ;
                    end
                    else begin
                        ptw_ack_valid_o <= 1'b1;
                        ptw_ack_o       <= ptw_ack_i;
                    end
                end
            end
            else begin
                ptw_ack_valid_o <= 1'b0;
            end
        end
    end

//=== hit inst
genvar ih;
generate
    for(ih=0; ih<INV_INFLY_NUM; ih++) begin : inv_hit_gen
        iommu_paf_tag_hit #(
        .PTW_REQ_TYPE               (PTW_REQ_TYPE               ), // = iommu_acd_pkg::PTW_REQ_TYPE,
        .PTW_ACK_TYPE               (PTW_ACK_TYPE               ), // = iommu_acd_pkg::PTW_ACK_TYPE,
        .INVALID_REQ_TYPE           (INVALID_REQ_TYPE           ), // = iommu_acd_pkg::INVALID_REQ_TYPE,
        .SPARE_PARAM                (1'b0                       )  // = 1'b0
        ) U_hit(
        .ptw_req_i                  (ptw_req_i              ),
        .ptw_ack_i                  (ptw_ack_i              ),
        .inv_req_valid_i            (inv_req_valid_i    [ih]),
        .inv_req_i                  (inv_req_i          [ih]),
        .csr_fctl_gxl_i             (csr_fctl_gxl_i         ),
        .inv_hit_o                  (inv_hit            [ih]),
        .spare_in                   (1'b0)
        );
    end
endgenerate

endmodule

