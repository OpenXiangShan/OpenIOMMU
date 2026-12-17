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

module iommu_acd_hpm_bus_handler #(
    parameter type          TRANSLATE_REQ_TYPE          = iommu_acd_pkg::TRANSLATE_REQ_TYPE
)(
    input  logic                                        clk,
    input  logic                                        rstn,
    
    input  logic                                        translate_req_valid_i,
    input  logic                                        translate_req_ready_i,
    input  TRANSLATE_REQ_TYPE                           translate_req_i,
    
    output iommu_acd_pkg::RISCV_HPMEVT_TYPE             riscv_hpmevt_intf_o,
    
    input  logic                                        spare_in
);

    iommu_acd_pkg::RISCV_HPMEVT_TYPE evt;

    always@(posedge clk or negedge rstn) begin
        if(~rstn) begin
            evt.valid   <= 1'b0;
            evt.did     <= 'd0;
            evt.pv      <= 'd0;
            evt.pid     <= 'd0;
            evt.gv      <= 'd0;
            evt.gscid   <= 'd0;
            evt.pscv    <= 'd0;
            evt.pscid   <= 'd0;
            evt.eventid <= iommu_acd_pkg::HPMEVENTID_DONOTCOUNT;
        end
        else begin
            if(translate_req_valid_i & translate_req_ready_i) begin
                evt.valid   <= 1'b1;
                evt.did     <= translate_req_i.device_id;
                evt.pv      <= translate_req_i.process_id_valid;
                evt.pid     <= translate_req_i.process_id;
                evt.gv      <= 'd0;
                evt.gscid   <= 'd0;
                evt.pscv    <= 'd0;
                evt.pscid   <= 'd0;
                evt.eventid <= translate_req_i.is_translated ? iommu_acd_pkg::HPMEVENTID_TRANSLATED_REQUEST : iommu_acd_pkg::HPMEVENTID_UNTRANSLATED_REQUEST;
            end
            else begin
                evt.valid   <= 1'b0;
            end
        end
    end
    assign riscv_hpmevt_intf_o.valid   = evt.valid  ;
    assign riscv_hpmevt_intf_o.did     = evt.did    ;
    assign riscv_hpmevt_intf_o.pv      = evt.pv     ;
    assign riscv_hpmevt_intf_o.pid     = evt.pid    ;
    assign riscv_hpmevt_intf_o.gv      = evt.gv     ;
    assign riscv_hpmevt_intf_o.gscid   = evt.gscid  ;
    assign riscv_hpmevt_intf_o.pscv    = evt.pscv   ;
    assign riscv_hpmevt_intf_o.pscid   = evt.pscid  ;
    assign riscv_hpmevt_intf_o.eventid = evt.eventid;

endmodule
