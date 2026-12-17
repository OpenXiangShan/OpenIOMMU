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
/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
// acd_fifo_id_queue
// a id&data couple fifo, which supports id targeted pop at any fifo location
// data with same id will always poped with the original input sequence
// use for AXI B or R different ID out-of-order handler
// 
// all input data (wdata) has a coupled id (wid) and stored with the original input sqeuencedepth
// 
// idxfifo  [0]   |   idxfifo[1]  |   idxfifo[2]  |   ....    |   idxfifo[DEPTH-1]
// .id      id0         id1             id2             id...
// .dat     data0       data1           data2           data...
// .v       1           1               1               1
//
// always outputs idxfifo[0]'s id and dat, indicates the oldest id&data
// 
// can pop data in any idxfifo[?] with id matchin
// but only output the oldest match idxfifo[?].dat
// for example, if id1 == id2 == id3 == ID, and rid == ID, idxfifo[1].dat will output at rdata
// 
// always keep the original input sequence in the queue, no bubble between idxfifo[?]
// as the example upper, after the pop, the stored idxfifos change as
//
// idxfifo  [0]   |   idxfifo[1]  |   idxfifo[2]  |   ....    |   idxfifo[DEPTH-1]
// .id      id0         id2             id3             id...
// .dat     data0       data2           data3           data...
// .v       1           1               1               1
//
// the id2&dat2 will be moved forward, so no bubble in idxfifo[1], all following idxfifo[?] also moved forward
// 
// when a new id&data inputs, always stored in the tail idxfifo[?]
//
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
module acd_fifo_id_queue #(
    parameter  ID_WIDTH         = 8,                // ID width
    parameter  IDX_WIDTH        = 3,                // queue depth idx width
    parameter  DEPTH            = 2**IDX_WIDTH,     // queue depth
    parameter  DATA_WIDTH       = 8,                // DATA width
    parameter  SPARE_PARA       = 0                 // NO USE
)(
    input  logic                            clk     ,
    input  logic                            rstn    ,

    input  logic                            push    ,           // pulse to push wid&wdata couple in, wid&wdata can only stored when push==1 and wfull==0, so if wfull==0, outside dirver should maintain the wid&wdata, otherwise will be dropped
    input  logic [ID_WIDTH-1:0]             wid     ,           //
    input  logic [DATA_WIDTH-1:0]           wdata   ,
    output logic                            wfull   ,           // indicates if all queue unit are occupied by a wid&wdata couple

    input  logic                            pop     ,           // pulse to pop a wdata that the coupled wid matched with rid, 
    input  logic [ID_WIDTH-1:0]             rid     ,
    output logic [DATA_WIDTH-1:0]           rdata   ,
    output logic                            rvalid  ,           // synced with rid (not pop), indicates if any valid wdata stored in the queue that coupled wid matched with rid
    output logic                            rempty  ,           // indicates if any wid&wdata stored in the queue

    output logic [ID_WIDTH-1:0]             ido     ,           // the oldest id output
    output logic [DATA_WIDTH-1:0]           datao   ,           // the oldest data output

    input  logic                            spare_in 
);

//=== Declare ===
    logic                           dopush, dopop;
    logic [DATA_WIDTH-1:0]          push_dat;
    logic [ID_WIDTH-1:0]            push_id;
    logic [IDX_WIDTH-1:0]           push_ptr;
    logic                           push_en;

    typedef struct packed {
        logic                       v;
        logic [ID_WIDTH-1:0]        id;
        logic [DATA_WIDTH-1:0]      dat;
    } idxfifo_t;

    idxfifo_t [DEPTH-1:0]           idxfifo;                    // store unit array
    idxfifo_t [DEPTH-1:0]           idxfifo_n;                  // 

    logic [IDX_WIDTH-1:0]           pop_idx_match_position;

    assign dopush   = push & (~wfull);                          // real store if push and non full
    assign dopop    = pop & (~rempty) & rvalid;                 // real pop if pop and non empty and do has a matching couple

    assign wfull    = idxfifo[DEPTH-1].v ? 1'b1 : 1'b0;
    assign rempty   = idxfifo[0].v ? 1'b0 : 1'b1;
    assign rdata    = idxfifo[pop_idx_match_position].dat;

    assign ido      = idxfifo[0].id;
    assign datao    = idxfifo[0].dat;

    always@(*) begin                                                                    // always find the valid matching unit with rid
        pop_idx_match_position  = 'd0;
        rvalid                  = 'd0;
        for(int unsigned lk=0; lk<DEPTH; lk++) begin
            if((idxfifo[DEPTH-1-lk].v==1'b1) & (idxfifo[DEPTH-1-lk].id==rid)) begin
                pop_idx_match_position  = IDX_WIDTH'(DEPTH-1-lk);
                rvalid                  = 'b1;
            end
        end
    end

    always@(*) begin                                                                    // always find the tail unit for wid&wdata store
        push_id  = 'd0;
        push_ptr = 'd0;
        push_en  = 'd0;
        push_dat = 'd0;
        for(int unsigned i=0; i<DEPTH; i++) begin
            if(dopush & (idxfifo[DEPTH-1-i].v==1'b0)) begin
                    push_id  = wid;
                    push_ptr = IDX_WIDTH'(DEPTH-1-i);
                    push_en  = 1'b1;
                    push_dat = wdata;
            end
        end
    end

    always@(*) begin                                                                    // idxfifo update
        for(int unsigned i=0; i<DEPTH; i++) begin
            if(~dopop) begin                                                            // NO-POP
                if(i==push_ptr && push_en==1'b1) begin                                  // but has a push in this cycle, just store the wid&wdat in the tail unit
                    idxfifo_n[i].id  = push_id;
                    idxfifo_n[i].dat = push_dat;
                    idxfifo_n[i].v   = 1'b1;
                end
                else                                                                    // other non-tail unit just keep its content
                    idxfifo_n[i]     = idxfifo[i];
            end
            else begin                                                                  // POP
                if(i<pop_idx_match_position)                                            // for unit that in front of matching unit, just keep its content
                    idxfifo_n[i] = idxfifo[i];
                else if(i>=pop_idx_match_position && i<DEPTH-1) begin                   // for unit that not in front of matching unit, move forward on step
                    if(i+1==push_ptr && push_en==1'b1) begin                            // if idxfifo[N] is current tail, should stored one step forward in idxfifo[N-1] as a POP is ongoing, otherwise a bubble generates
                        idxfifo_n[i].id  = push_id;
                        idxfifo_n[i].dat = push_dat;
                        idxfifo_n[i].v   = 1'b1;
                    end
                    else
                        idxfifo_n[i]     = idxfifo[i+1];                                // for the unit that in front of the last but one, keep its content
                end
                else begin                                                              // idxfifo[N-1] always be invalided when POP
                    idxfifo_n[i].id      = 'd0;
                    idxfifo_n[i].dat     = 'd0;
                    idxfifo_n[i].v       = 'b0;
                end
            end
        end
    end

    always@(posedge clk or negedge rstn)begin                                           // update idxfifo contents
        if(~rstn) begin
            for(int unsigned kn=0; kn<DEPTH; kn++) begin
                idxfifo[kn] <= {{IDX_WIDTH{1'b0}}, 1'b0};
            end
        end
        else begin
            idxfifo <= idxfifo_n;
        end
    end


endmodule

