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

module iommu_acd_hpm_top (
    input  logic                                    clk,
    input  logic                                    rstn,
    // CSR                                          
    input  logic                                    iocountinh_i         [1:31],
    input  logic [14:0]                             iohpmevt_eventid_i   [1:31],
    input  logic                                    iohpmevt_dmask_i     [1:31],
    input  logic [19:0]                             iohpmevt_pid_pscid_i [1:31],
    input  logic [23:0]                             iohpmevt_did_gscid_i [1:31],
    input  logic                                    iohpmevt_pv_pscv_i   [1:31],
    input  logic                                    iohpmevt_dv_gscv_i   [1:31],
    input  logic                                    iohpmevt_idt_i       [1:31],
    input  logic                                    iommu_ipsr_pmip_clr_i      ,
    input  logic [63:0]                             iohpmctr_counter_i   [1:31],
    output logic                                    iohpmevt_of_o        [1:31],
    output logic [63:0]                             iohpmctr_counter_o   [1:31],
    // event                                        
    input  iommu_acd_pkg::RISCV_HPMEVT_TYPE         riscv_hpmevt_intf_i[1:0],
    //                                              
    input  logic                                    spare_in                                           
);

genvar i;
generate
    for(i=1; i<32; i++) begin : hpm_cnt_gen
        iommu_acd_riscv_hpm_cnt#(
        .EVTIN_NUM              (2                          )  // = 0
        ) U_riscv_hpm_cnt(                                                                                          
        .clk                        (clk                        ),
        .rstn                       (rstn                       ),
        .inhibit_i                  (iocountinh_i            [i]),
        .eventid_i                  (iohpmevt_eventid_i      [i]),
        .dmask_i                    (iohpmevt_dmask_i        [i]),
        .pid_pscid_i                (iohpmevt_pid_pscid_i    [i]),
        .did_gscid_i                (iohpmevt_did_gscid_i    [i]),
        .pv_pscv_i                  (iohpmevt_pv_pscv_i      [i]),
        .dv_gscv_i                  (iohpmevt_dv_gscv_i      [i]),
        .idt_i                      (iohpmevt_idt_i          [i]),
        .ipsr_pmip_clr_i            (iommu_ipsr_pmip_clr_i      ),
        .iohpmctr_counter_i         (iohpmctr_counter_i      [i]),
        .of_o                       (iohpmevt_of_o           [i]),
        .counter_o                  (iohpmctr_counter_o      [i]),
        .riscv_hpmevt_intf_i        (riscv_hpmevt_intf_i        ), //[EVTIN_NUM-1:0]
        .spare_in                   (1'b0                       )
        );
    end
endgenerate

endmodule
