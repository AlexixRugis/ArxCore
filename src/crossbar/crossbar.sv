// Crossbar M master -> N slave (+ встроенный error-slave для адресов вне карты).
// Правила (упрощают маршрутизацию ответов без id-reorder):
//  1) master держит запросы только к одному slave, пока у него есть незавершённые;
//  2) slave обслуживает одного master, пока у него есть незавершённые запросы;
//  3) выбор master на свободный slave: round-robin.
module crossbar
  import mem_map_pkg::*;
#(
    parameter int unsigned M          = 2,
    parameter int unsigned N          = 3,
    parameter int unsigned MAX_OUT    = 4,
    parameter int unsigned ADDR_WIDTH = 32,
    parameter int unsigned XLEN       = 32,
    parameter int unsigned ID_WIDTH   = 4,
    parameter region_vec_t BASES      = '0,
    parameter region_vec_t MASKS      = '0
) (
    input  logic       clk,
    input  logic       rst_n,

    mem_req_if.slave   mst_req  [M],
    mem_resp_if.master mst_resp [M],

    mem_req_if.master  slv_req  [N],
    mem_resp_if.slave  slv_resp [N]
);

  localparam int NS    = N + 1;               // + error-slave с индексом N
  localparam int SEL_W = $clog2(NS);
  localparam int M_W   = (M > 1) ? $clog2(M) : 1;
  localparam int CNT_W = $clog2(MAX_OUT + 1);

  // ---------------- master-сторона (плоские массивы) ----------------
  logic [M-1:0]          mq_valid, mq_ready, mr_valid, mr_ready;
  logic [ID_WIDTH-1:0]   mq_id [M];
  logic [ADDR_WIDTH-1:0] mq_addr [M];
  logic                  mq_we [M];
  logic [XLEN/8-1:0]     mq_be [M];
  logic [XLEN-1:0]       mq_wdata [M];
  logic [ID_WIDTH-1:0]   mr_id [M];
  logic                  mr_we [M], mr_err [M];
  logic [XLEN-1:0]       mr_rdata [M];

  for (genvar m = 0; m < M; m++) begin : g_m
    assign mq_valid[m]       = mst_req[m].valid;
    assign mq_id[m]          = mst_req[m].id;
    assign mq_addr[m]        = mst_req[m].addr;
    assign mq_we[m]          = mst_req[m].we;
    assign mq_be[m]          = mst_req[m].be;
    assign mq_wdata[m]       = mst_req[m].wdata;
    assign mst_req[m].ready    = mq_ready[m];

    assign mst_resp[m].valid   = mr_valid[m];
    assign mst_resp[m].id      = mr_id[m];
    assign mst_resp[m].we      = mr_we[m];
    assign mst_resp[m].error   = mr_err[m];
    assign mst_resp[m].rdata   = mr_rdata[m];
    assign mr_ready[m]       = mst_resp[m].ready;
  end

  // ---------------- slave-сторона (+ error-slave) ----------------
  logic [NS-1:0]         sq_valid, sq_ready, sr_valid, sr_ready;
  logic [ID_WIDTH-1:0]   sq_id [NS];
  logic [ADDR_WIDTH-1:0] sq_addr [NS];
  logic                  sq_we [NS];
  logic [XLEN/8-1:0]     sq_be [NS];
  logic [XLEN-1:0]       sq_wdata [NS];
  logic [ID_WIDTH-1:0]   sr_id [NS];
  logic                  sr_we [NS], sr_err [NS];
  logic [XLEN-1:0]       sr_rdata [NS];

  logic                  err_valid_q, err_we_q;
  logic [ID_WIDTH-1:0]   err_id_q;

  for (genvar n = 0; n < N; n++) begin : g_s
    assign slv_req[n].valid    = sq_valid[n];
    assign slv_req[n].id       = sq_id[n];
    assign slv_req[n].addr     = sq_addr[n];
    assign slv_req[n].we       = sq_we[n];
    assign slv_req[n].be       = sq_be[n];
    assign slv_req[n].wdata    = sq_wdata[n];
    assign sq_ready[n]       = slv_req[n].ready;

    assign sr_valid[n]       = slv_resp[n].valid;
    assign sr_id[n]          = slv_resp[n].id;
    assign sr_we[n]          = slv_resp[n].we;
    assign sr_err[n]         = slv_resp[n].error;
    assign sr_rdata[n]       = slv_resp[n].rdata;
    assign slv_resp[n].ready   = sr_ready[n];
  end

  assign sq_ready[N] = !err_valid_q;
  assign sr_valid[N] = err_valid_q;
  assign sr_id[N]    = err_id_q;
  assign sr_we[N]    = err_we_q;
  assign sr_err[N]   = 1'b1;
  assign sr_rdata[N] = '0;

  // ---------------- состояние ----------------
  logic [CNT_W-1:0] mcnt_q [M];
  logic [SEL_W-1:0] mcur_q [M];
  logic [CNT_W-1:0] scnt_q [NS];
  logic [M_W-1:0]   sowner_q [NS];
  logic [M_W-1:0]   rr_q [NS];

  // ---------------- декодирование и арбитраж ----------------
  logic [SEL_W-1:0] msel [M];
  logic [M-1:0]     ord_ok;
  logic [M-1:0]     want [NS];
  logic [M-1:0]     gnt  [NS];
  logic [M_W-1:0]   gidx [NS];

  always_comb begin
    for (int m = 0; m < M; m++) begin
      msel[m]   = SEL_W'(region_lookup(32'(mq_addr[m]), BASES, MASKS, N));
      ord_ok[m] = (mcnt_q[m] == 0 || mcur_q[m] == msel[m]) && (mcnt_q[m] != CNT_W'(MAX_OUT));
    end
  end

  always_comb begin
    int unsigned idx;
    logic        found;
    for (int n = 0; n < NS; n++) begin
      for (int m = 0; m < M; m++)
        want[n][m] = mq_valid[m] && ord_ok[m] && (int'(msel[m]) == n);

      gnt[n]  = '0;
      gidx[n] = '0;
      found   = 1'b0;
      idx     = 0;
      if (scnt_q[n] != 0) begin
        if (scnt_q[n] != CNT_W'(MAX_OUT) && want[n][sowner_q[n]]) begin
          gnt[n][sowner_q[n]] = 1'b1;
          gidx[n]             = sowner_q[n];
        end
      end else begin
        for (int k = 0; k < M; k++) begin
          idx = (int'(rr_q[n]) + k) % M;
          if (!found && want[n][idx]) begin
            gnt[n][idx] = 1'b1;
            gidx[n]     = M_W'(idx);
            found       = 1'b1;
          end
        end
      end
    end
  end

  // запрос master -> slave
  always_comb begin
    for (int n = 0; n < NS; n++) begin
      sq_valid[n] = |gnt[n];
      sq_id[n]    = mq_id[gidx[n]];
      sq_addr[n]  = mq_addr[gidx[n]];
      sq_we[n]    = mq_we[gidx[n]];
      sq_be[n]    = mq_be[gidx[n]];
      sq_wdata[n] = mq_wdata[gidx[n]];
    end
    for (int m = 0; m < M; m++) begin
      mq_ready[m] = 1'b0;
      for (int n = 0; n < NS; n++)
        if (gnt[n][m] && sq_ready[n]) mq_ready[m] = 1'b1;
    end
  end

  // ответ slave -> master-владелец
  always_comb begin
    for (int m = 0; m < M; m++) begin
      mr_valid[m] = 1'b0;
      mr_id[m]    = '0;
      mr_we[m]    = 1'b0;
      mr_err[m]   = 1'b0;
      mr_rdata[m] = '0;
      for (int n = 0; n < NS; n++)
        if (sr_valid[n] && scnt_q[n] != 0 && int'(sowner_q[n]) == m) begin
          mr_valid[m] = 1'b1;
          mr_id[m]    = sr_id[n];
          mr_we[m]    = sr_we[n];
          mr_err[m]   = sr_err[n];
          mr_rdata[m] = sr_rdata[n];
        end
    end
    for (int n = 0; n < NS; n++)
      sr_ready[n] = (scnt_q[n] != 0) && mr_ready[sowner_q[n]];
  end

  // ---------------- обновление счётчиков ----------------
  logic [NS-1:0] sfire, rfire;
  logic [M-1:0]  mfire_q, mfire_r;
  always_comb begin
    sfire   = sq_valid & sq_ready;
    rfire   = sr_valid & sr_ready;
    mfire_q = mq_valid & mq_ready;
    mfire_r = mr_valid & mr_ready;
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      for (int m = 0; m < M; m++) begin mcnt_q[m] <= '0; mcur_q[m] <= '0; end
      for (int n = 0; n < NS; n++) begin scnt_q[n] <= '0; sowner_q[n] <= '0; rr_q[n] <= '0; end
      err_valid_q <= 1'b0;
      err_id_q    <= '0;
      err_we_q    <= 1'b0;
    end else begin
      for (int m = 0; m < M; m++) begin
        mcnt_q[m] <= mcnt_q[m] + CNT_W'(mfire_q[m]) - CNT_W'(mfire_r[m]);
        if (mfire_q[m]) mcur_q[m] <= msel[m];
      end
      for (int n = 0; n < NS; n++) begin
        scnt_q[n] <= scnt_q[n] + CNT_W'(sfire[n]) - CNT_W'(rfire[n]);
        if (sfire[n]) begin
          if (scnt_q[n] == 0) sowner_q[n] <= gidx[n];
          rr_q[n] <= M_W'((int'(gidx[n]) + 1) % M);
        end
      end
      if (sfire[N]) begin
        err_valid_q <= 1'b1;
        err_id_q    <= sq_id[N];
        err_we_q    <= sq_we[N];
      end else if (rfire[N]) begin
        err_valid_q <= 1'b0;
      end
    end
  end

endmodule