
package mem_map_pkg;

  localparam int unsigned MAX_REGIONS = 4;
  typedef logic [MAX_REGIONS*32-1:0] region_vec_t;

  // Регион i занимает адреса, для которых (addr & MASKS[i]) == BASES[i].
  // Регион 0 лежит в младших 32 битах вектора:
  //   .BASES({32'h8000_0000, 32'h0000_0000}) -> region0 = 0x0000_0000
  // Возвращает индекс региона или n, если адрес не попал никуда.
  // При пересечении побеждает меньший индекс.
  function automatic int unsigned region_lookup(input logic [31:0] addr, input region_vec_t bases,
                                                input region_vec_t masks, input int unsigned n);
    region_lookup = n;
    for (int i = int'(n) - 1; i >= 0; i--)
    if ((addr & masks[i*32+:32]) == bases[i*32+:32]) region_lookup = i;
  endfunction

endpackage
