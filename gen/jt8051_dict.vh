reg jsr_en;
reg [14:0] jsr_ua, jsr_ret, uaddr;

// wire [2:0] addr_sel;
// wire [4:0] alu_sel;
// wire [1:0] code_sel;
// wire [3:0] cond_sel;
// wire [4:0] dst_sel;
// wire [2:0] flag_sel;
// wire [5:0] jsr_sel;
// wire [3:0] pc_sel;
// wire [4:0] src_sel;
// wire [1:0] x_sel;
// wire [1:0] xwr_sel;

// wire       x_acc;
// wire       sp_dec;
// wire       sp_inc;
// wire       ni;
// wire       latch;
// wire       reti;
// wire       wr;

// Tang port: compact microcode. The original 32768 x 48 ROM is mostly empty
// and has only 173 distinct words. It is stored as
//   ucode_base : first packed word of each micro-routine (logic, below)
//   ucode_pidx : packed routine slots -> dictionary index (block RAM)
//   ucode_dict : the distinct 48-bit words (block RAM)
// Both RAMs are read starting from the *next* micro address, so ucode_data is
// valid one clock after each cen pulse instead of immediately. jt8051 already
// requires idle cycles between cen pulses; with cen_mcu at 1/3 of clk24 this
// is cycle-exact at every cen edge (checked by sim/tb_mcu.v, which runs the
// original and this version side by side on random programs).
// NanoDeco: the index is kept in 2048x9 block RAMs (see src/nd_rom9.v)
reg  [47:0] ucode_dict[0:255];
wire [ 7:0] ucode_iq;
reg  [47:0] ucode_q;
wire [ 8:0] pidx_q0, pidx_q1;
reg         pidx_hi;

initial $readmemb("jt8051_dict.uc",  ucode_dict);
reg  [11:0] ucode_base;
wire [47:0] ucode_data;
wire [14:0] nx_uaddr;



// mirrors the uaddr update in jt8051_ctrl's always block
assign nx_uaddr = rst  ? FETCH0_SEQA :
                  !cen ? uaddr :
                  jsr_en ? jsr_ua :
                  ni   ? (irq_take ? ISR_SEQA : {1'b0,ir,6'd0}) :
                         uaddr+15'd1;

always @* begin
    case( nx_uaddr[14:6] )
        9'd0: ucode_base = 12'd1;
        9'd1: ucode_base = 12'd11;
        9'd2: ucode_base = 12'd28;
        9'd3: ucode_base = 12'd40;
        9'd4: ucode_base = 12'd50;
        9'd5: ucode_base = 12'd59;
        9'd6: ucode_base = 12'd65;
        9'd7: ucode_base = 12'd71;
        9'd8: ucode_base = 12'd77;
        9'd9: ucode_base = 12'd84;
        9'd10: ucode_base = 12'd91;
        9'd11: ucode_base = 12'd98;
        9'd12: ucode_base = 12'd105;
        9'd13: ucode_base = 12'd112;
        9'd14: ucode_base = 12'd119;
        9'd15: ucode_base = 12'd126;
        9'd16: ucode_base = 12'd133;
        9'd17: ucode_base = 12'd142;
        9'd18: ucode_base = 12'd159;
        9'd19: ucode_base = 12'd171;
        9'd20: ucode_base = 12'd181;
        9'd21: ucode_base = 12'd190;
        9'd22: ucode_base = 12'd196;
        9'd23: ucode_base = 12'd202;
        9'd24: ucode_base = 12'd208;
        9'd25: ucode_base = 12'd215;
        9'd26: ucode_base = 12'd222;
        9'd27: ucode_base = 12'd229;
        9'd28: ucode_base = 12'd236;
        9'd29: ucode_base = 12'd243;
        9'd30: ucode_base = 12'd250;
        9'd31: ucode_base = 12'd257;
        9'd32: ucode_base = 12'd264;
        9'd33: ucode_base = 12'd273;
        9'd34: ucode_base = 12'd290;
        9'd35: ucode_base = 12'd312;
        9'd36: ucode_base = 12'd322;
        9'd37: ucode_base = 12'd330;
        9'd38: ucode_base = 12'd336;
        9'd39: ucode_base = 12'd342;
        9'd40: ucode_base = 12'd348;
        9'd41: ucode_base = 12'd355;
        9'd42: ucode_base = 12'd362;
        9'd43: ucode_base = 12'd369;
        9'd44: ucode_base = 12'd376;
        9'd45: ucode_base = 12'd383;
        9'd46: ucode_base = 12'd390;
        9'd47: ucode_base = 12'd397;
        9'd48: ucode_base = 12'd404;
        9'd49: ucode_base = 12'd413;
        9'd50: ucode_base = 12'd430;
        9'd51: ucode_base = 12'd452;
        9'd52: ucode_base = 12'd462;
        9'd53: ucode_base = 12'd470;
        9'd54: ucode_base = 12'd476;
        9'd55: ucode_base = 12'd482;
        9'd56: ucode_base = 12'd488;
        9'd57: ucode_base = 12'd495;
        9'd58: ucode_base = 12'd502;
        9'd59: ucode_base = 12'd509;
        9'd60: ucode_base = 12'd516;
        9'd61: ucode_base = 12'd523;
        9'd62: ucode_base = 12'd530;
        9'd63: ucode_base = 12'd537;
        9'd64: ucode_base = 12'd544;
        9'd65: ucode_base = 12'd561;
        9'd66: ucode_base = 12'd578;
        9'd67: ucode_base = 12'd584;
        9'd68: ucode_base = 12'd600;
        9'd69: ucode_base = 12'd608;
        9'd70: ucode_base = 12'd614;
        9'd71: ucode_base = 12'd620;
        9'd72: ucode_base = 12'd626;
        9'd73: ucode_base = 12'd633;
        9'd74: ucode_base = 12'd640;
        9'd75: ucode_base = 12'd647;
        9'd76: ucode_base = 12'd654;
        9'd77: ucode_base = 12'd661;
        9'd78: ucode_base = 12'd668;
        9'd79: ucode_base = 12'd675;
        9'd80: ucode_base = 12'd682;
        9'd81: ucode_base = 12'd699;
        9'd82: ucode_base = 12'd716;
        9'd83: ucode_base = 12'd722;
        9'd84: ucode_base = 12'd738;
        9'd85: ucode_base = 12'd746;
        9'd86: ucode_base = 12'd752;
        9'd87: ucode_base = 12'd758;
        9'd88: ucode_base = 12'd764;
        9'd89: ucode_base = 12'd771;
        9'd90: ucode_base = 12'd778;
        9'd91: ucode_base = 12'd785;
        9'd92: ucode_base = 12'd792;
        9'd93: ucode_base = 12'd799;
        9'd94: ucode_base = 12'd806;
        9'd95: ucode_base = 12'd813;
        9'd96: ucode_base = 12'd820;
        9'd97: ucode_base = 12'd837;
        9'd98: ucode_base = 12'd854;
        9'd99: ucode_base = 12'd860;
        9'd100: ucode_base = 12'd876;
        9'd101: ucode_base = 12'd884;
        9'd102: ucode_base = 12'd890;
        9'd103: ucode_base = 12'd896;
        9'd104: ucode_base = 12'd902;
        9'd105: ucode_base = 12'd909;
        9'd106: ucode_base = 12'd916;
        9'd107: ucode_base = 12'd923;
        9'd108: ucode_base = 12'd930;
        9'd109: ucode_base = 12'd937;
        9'd110: ucode_base = 12'd944;
        9'd111: ucode_base = 12'd951;
        9'd112: ucode_base = 12'd958;
        9'd113: ucode_base = 12'd975;
        9'd114: ucode_base = 12'd992;
        9'd115: ucode_base = 12'd1010;
        9'd116: ucode_base = 12'd1032;
        9'd117: ucode_base = 12'd1040;
        9'd118: ucode_base = 12'd1052;
        9'd119: ucode_base = 12'd1058;
        9'd120: ucode_base = 12'd1064;
        9'd121: ucode_base = 12'd1072;
        9'd122: ucode_base = 12'd1080;
        9'd123: ucode_base = 12'd1088;
        9'd124: ucode_base = 12'd1096;
        9'd125: ucode_base = 12'd1104;
        9'd126: ucode_base = 12'd1112;
        9'd127: ucode_base = 12'd1120;
        9'd128: ucode_base = 12'd1128;
        9'd129: ucode_base = 12'd1145;
        9'd130: ucode_base = 12'd1162;
        9'd131: ucode_base = 12'd1180;
        9'd132: ucode_base = 12'd1197;
        9'd133: ucode_base = 12'd1243;
        9'd134: ucode_base = 12'd1251;
        9'd135: ucode_base = 12'd1262;
        9'd136: ucode_base = 12'd1273;
        9'd137: ucode_base = 12'd1287;
        9'd138: ucode_base = 12'd1301;
        9'd139: ucode_base = 12'd1315;
        9'd140: ucode_base = 12'd1329;
        9'd141: ucode_base = 12'd1343;
        9'd142: ucode_base = 12'd1357;
        9'd143: ucode_base = 12'd1371;
        9'd144: ucode_base = 12'd1385;
        9'd145: ucode_base = 12'd1397;
        9'd146: ucode_base = 12'd1414;
        9'd147: ucode_base = 12'd1432;
        9'd148: ucode_base = 12'd1449;
        9'd149: ucode_base = 12'd1457;
        9'd150: ucode_base = 12'd1463;
        9'd151: ucode_base = 12'd1469;
        9'd152: ucode_base = 12'd1475;
        9'd153: ucode_base = 12'd1482;
        9'd154: ucode_base = 12'd1489;
        9'd155: ucode_base = 12'd1496;
        9'd156: ucode_base = 12'd1503;
        9'd157: ucode_base = 12'd1510;
        9'd158: ucode_base = 12'd1517;
        9'd159: ucode_base = 12'd1524;
        9'd160: ucode_base = 12'd1531;
        9'd161: ucode_base = 12'd1545;
        9'd162: ucode_base = 12'd1562;
        9'd163: ucode_base = 12'd1568;
        9'd164: ucode_base = 12'd1589;
        9'd165: ucode_base = 12'd1635;
        9'd166: ucode_base = 12'd1645;
        9'd167: ucode_base = 12'd1656;
        9'd168: ucode_base = 12'd1667;
        9'd169: ucode_base = 12'd1685;
        9'd170: ucode_base = 12'd1703;
        9'd171: ucode_base = 12'd1721;
        9'd172: ucode_base = 12'd1739;
        9'd173: ucode_base = 12'd1757;
        9'd174: ucode_base = 12'd1775;
        9'd175: ucode_base = 12'd1793;
        9'd176: ucode_base = 12'd1811;
        9'd177: ucode_base = 12'd1825;
        9'd178: ucode_base = 12'd1842;
        9'd179: ucode_base = 12'd1848;
        9'd180: ucode_base = 12'd1857;
        9'd181: ucode_base = 12'd1875;
        9'd182: ucode_base = 12'd1891;
        9'd183: ucode_base = 12'd1903;
        9'd184: ucode_base = 12'd1915;
        9'd185: ucode_base = 12'd1931;
        9'd186: ucode_base = 12'd1947;
        9'd187: ucode_base = 12'd1963;
        9'd188: ucode_base = 12'd1979;
        9'd189: ucode_base = 12'd1995;
        9'd190: ucode_base = 12'd2011;
        9'd191: ucode_base = 12'd2027;
        9'd192: ucode_base = 12'd2043;
        9'd193: ucode_base = 12'd2061;
        9'd194: ucode_base = 12'd2078;
        9'd195: ucode_base = 12'd2084;
        9'd196: ucode_base = 12'd2093;
        9'd197: ucode_base = 12'd2103;
        9'd198: ucode_base = 12'd2109;
        9'd199: ucode_base = 12'd2115;
        9'd200: ucode_base = 12'd2121;
        9'd201: ucode_base = 12'd2128;
        9'd202: ucode_base = 12'd2135;
        9'd203: ucode_base = 12'd2142;
        9'd204: ucode_base = 12'd2149;
        9'd205: ucode_base = 12'd2156;
        9'd206: ucode_base = 12'd2163;
        9'd207: ucode_base = 12'd2170;
        9'd208: ucode_base = 12'd2177;
        9'd209: ucode_base = 12'd2195;
        9'd210: ucode_base = 12'd2212;
        9'd211: ucode_base = 12'd2218;
        9'd212: ucode_base = 12'd2227;
        9'd213: ucode_base = 12'd2237;
        9'd214: ucode_base = 12'd2253;
        9'd215: ucode_base = 12'd2259;
        9'd216: ucode_base = 12'd2265;
        9'd217: ucode_base = 12'd2283;
        9'd218: ucode_base = 12'd2301;
        9'd219: ucode_base = 12'd2319;
        9'd220: ucode_base = 12'd2337;
        9'd221: ucode_base = 12'd2355;
        9'd222: ucode_base = 12'd2373;
        9'd223: ucode_base = 12'd2391;
        9'd224: ucode_base = 12'd2409;
        9'd225: ucode_base = 12'd2430;
        9'd226: ucode_base = 12'd2447;
        9'd227: ucode_base = 12'd2465;
        9'd228: ucode_base = 12'd2483;
        9'd229: ucode_base = 12'd2492;
        9'd230: ucode_base = 12'd2498;
        9'd231: ucode_base = 12'd2504;
        9'd232: ucode_base = 12'd2510;
        9'd233: ucode_base = 12'd2517;
        9'd234: ucode_base = 12'd2524;
        9'd235: ucode_base = 12'd2531;
        9'd236: ucode_base = 12'd2538;
        9'd237: ucode_base = 12'd2545;
        9'd238: ucode_base = 12'd2552;
        9'd239: ucode_base = 12'd2559;
        9'd240: ucode_base = 12'd2566;
        9'd241: ucode_base = 12'd2587;
        9'd242: ucode_base = 12'd2604;
        9'd243: ucode_base = 12'd2622;
        9'd244: ucode_base = 12'd2640;
        9'd245: ucode_base = 12'd2649;
        9'd246: ucode_base = 12'd2655;
        9'd247: ucode_base = 12'd2661;
        9'd248: ucode_base = 12'd2667;
        9'd249: ucode_base = 12'd2676;
        9'd250: ucode_base = 12'd2685;
        9'd251: ucode_base = 12'd2694;
        9'd252: ucode_base = 12'd2703;
        9'd253: ucode_base = 12'd2712;
        9'd254: ucode_base = 12'd2721;
        9'd255: ucode_base = 12'd2730;
        9'd256: ucode_base = 12'd2739;
        9'd257: ucode_base = 12'd2742;
        9'd258: ucode_base = 12'd2744;
        9'd259: ucode_base = 12'd2747;
        9'd260: ucode_base = 12'd2748;
        9'd261: ucode_base = 12'd2750;
        9'd262: ucode_base = 12'd2755;
        9'd263: ucode_base = 12'd2765;
        9'd264: ucode_base = 12'd2770;
        9'd265: ucode_base = 12'd2775;
        9'd266: ucode_base = 12'd2779;
        9'd267: ucode_base = 12'd2783;
        9'd268: ucode_base = 12'd2793;
        9'd269: ucode_base = 12'd2799;
        9'd270: ucode_base = 12'd2805;
        9'd271: ucode_base = 12'd2808;
        9'd272: ucode_base = 12'd2812;
        9'd273: ucode_base = 12'd2816;
        9'd274: ucode_base = 12'd2820;
        9'd275: ucode_base = 12'd2824;
        9'd276: ucode_base = 12'd2837;
        9'd277: ucode_base = 12'd2850;
        9'd278: ucode_base = 12'd2855;
        9'd279: ucode_base = 12'd2860;
        9'd280: ucode_base = 12'd2861;
        9'd281: ucode_base = 12'd2865;
        9'd282: ucode_base = 12'd2873;
        9'd283: ucode_base = 12'd2887;
        9'd284: ucode_base = 12'd2898;
        9'd285: ucode_base = 12'd2909;
        9'd286: ucode_base = 12'd2917;
        9'd287: ucode_base = 12'd2921;
        9'd288: ucode_base = 12'd2927;
        9'd289: ucode_base = 12'd2937;
        9'd290: ucode_base = 12'd2943;
        9'd291: ucode_base = 12'd2949;
        9'd292: ucode_base = 12'd2955;
        9'd293: ucode_base = 12'd2963;
        9'd294: ucode_base = 12'd2967;
        default: ucode_base = 12'd0;
    endcase
end

wire [11:0] pidx_a = ucode_base + {6'd0, nx_uaddr[5:0]};
always @(posedge clk) pidx_hi <= pidx_a[11];
nd_rom9x1 #(.FILE("pidx9_0.hex")) u_pidx0( .clk(clk), .a(pidx_a[10:0]), .q(pidx_q0) );
nd_rom9x1 #(.FILE("pidx9_1.hex")) u_pidx1( .clk(clk), .a(pidx_a[10:0]), .q(pidx_q1) );
assign ucode_iq = pidx_hi ? pidx_q1[7:0] : pidx_q0[7:0];
always @(posedge clk) ucode_q <= ucode_dict[ ucode_iq ];
assign ucode_data = ucode_q;

assign x_acc      = ucode_data[ 0+:1];
assign sp_dec     = ucode_data[15+:1];
assign sp_inc     = ucode_data[24+:1];
assign ni         = ucode_data[31+:1];
assign latch      = ucode_data[32+:1];
assign reti       = ucode_data[37+:1];
assign wr         = ucode_data[43+:1];
assign addr_sel   = ucode_data[ 1+:3];
assign alu_sel    = ucode_data[ 4+:5];
assign code_sel   = ucode_data[ 9+:2];
assign cond_sel   = ucode_data[11+:4];
assign dst_sel    = ucode_data[16+:5];
assign flag_sel   = ucode_data[21+:3];
assign jsr_sel    = ucode_data[25+:6];
assign pc_sel     = ucode_data[33+:4];
assign src_sel    = ucode_data[38+:5];
assign x_sel      = ucode_data[44+:2];
assign xwr_sel    = ucode_data[46+:2];


always @* begin
    case( jsr_sel )
        FETCH_JSR:   begin jsr_en=1; jsr_ua = 15'h101*15'd64; end 
        ISRFETCH_JSR: begin jsr_en=1; jsr_ua = 15'h102*15'd64; end 
        NONE_JSR:    begin jsr_en=1; jsr_ua = 15'h103*15'd64; end 
        IMM_JSR:     begin jsr_en=1; jsr_ua = 15'h104*15'd64; end 
        REL_JSR:     begin jsr_en=1; jsr_ua = 15'h105*15'd64; end 
        ABS_JSR:     begin jsr_en=1; jsr_ua = 15'h106*15'd64; end 
        AJMP_JSR:    begin jsr_en=1; jsr_ua = 15'h107*15'd64; end 
        ACALL_JSR:   begin jsr_en=1; jsr_ua = 15'h108*15'd64; end 
        DIRECT_JSR:  begin jsr_en=1; jsr_ua = 15'h109*15'd64; end 
        DIRECTL_JSR: begin jsr_en=1; jsr_ua = 15'h10A*15'd64; end 
        DIMM_JSR:    begin jsr_en=1; jsr_ua = 15'h10B*15'd64; end 
        DIRECTIMML_JSR: begin jsr_en=1; jsr_ua = 15'h10D*15'd64; end 
        RN_JSR:      begin jsr_en=1; jsr_ua = 15'h10E*15'd64; end 
        RI_JSR:      begin jsr_en=1; jsr_ua = 15'h10F*15'd64; end 
        RIIMM_JSR:   begin jsr_en=1; jsr_ua = 15'h110*15'd64; end 
        BIT_JSR:     begin jsr_en=1; jsr_ua = 15'h111*15'd64; end 
        BITL_JSR:    begin jsr_en=1; jsr_ua = 15'h112*15'd64; end 
        BITREL_JSR:  begin jsr_en=1; jsr_ua = 15'h113*15'd64; end 
        BITRELL_JSR: begin jsr_en=1; jsr_ua = 15'h114*15'd64; end 
        APC_JSR:     begin jsr_en=1; jsr_ua = 15'h115*15'd64; end 
        ADPTR_JSR:   begin jsr_en=1; jsr_ua = 15'h116*15'd64; end 
        XDPTR_JSR:   begin jsr_en=1; jsr_ua = 15'h117*15'd64; end 
        XRI_JSR:     begin jsr_en=1; jsr_ua = 15'h118*15'd64; end 
        NBIT_JSR:    begin jsr_en=1; jsr_ua = 15'h119*15'd64; end 
        DDIRECT_JSR: begin jsr_en=1; jsr_ua = 15'h11A*15'd64; end 
        RIDIRECT_JSR: begin jsr_en=1; jsr_ua = 15'h11B*15'd64; end 
        DIRECTRI_JSR: begin jsr_en=1; jsr_ua = 15'h11C*15'd64; end 
        RNDIRECT_JSR: begin jsr_en=1; jsr_ua = 15'h11D*15'd64; end 
        CJNEI_JSR:   begin jsr_en=1; jsr_ua = 15'h11E*15'd64; end 
        CJNED_JSR:   begin jsr_en=1; jsr_ua = 15'h11F*15'd64; end 
        CJNERI_JSR:  begin jsr_en=1; jsr_ua = 15'h120*15'd64; end 
        CJNERN_JSR:  begin jsr_en=1; jsr_ua = 15'h121*15'd64; end 
        DIRECTRELL_JSR: begin jsr_en=1; jsr_ua = 15'h123*15'd64; end 
        RNREL_JSR:   begin jsr_en=1; jsr_ua = 15'h125*15'd64; end 
        RET_JSR:     begin jsr_en=1; jsr_ua = jsr_ret; end
        default:     begin jsr_en=0; jsr_ua = 'h00; end
    endcase
end
