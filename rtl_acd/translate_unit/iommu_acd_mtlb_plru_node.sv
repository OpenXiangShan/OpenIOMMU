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

module iommu_acd_mtlb_plru_node (
    input  logic        update_valid,
    input  logic [1:0]  direct_in,
    output logic        direct_out,
    input  logic        point_ori,
    output logic        point_new,
    input  logic        point_in,
    output logic [1:0]  point_out
);
    logic               point;

    always@(*) begin
        if(direct_out & update_valid) begin
            case(direct_in)
            2'b01: point = 1'b1;
            2'b10: point = 1'b0;
            2'b11: point = point_ori;
            default:point = point_ori;
            endcase
        end
        else
            point = point_ori;
    end

    assign direct_out = |direct_in;

    assign point_out[0]  = point_in & ~point_ori;
    assign point_out[1]  = point_in &  point_ori;

    assign point_new = point;

endmodule
