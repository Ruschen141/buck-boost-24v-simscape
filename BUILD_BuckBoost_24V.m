%% =========================================================================
%  BUILD_BuckBoost_24V.m  (v6 - Port handle baglantilar, tam uyumlu)
%  =========================================================================
%  Gereksinim : Simscape  +  Simscape Electrical  (R2018b+)
%  Kullanim   : >> BUILD_BuckBoost_24V
% =========================================================================

clear; clc;
fprintf('=============================================================\n');
fprintf('  Buck-Boost 24V  --  SLX Olusturuluyor (v6)\n');
fprintf('=============================================================\n\n');

%% =========================================================================
%  1. KUTUPHANELERI YUKLE
%% =========================================================================
fprintf('[1/6] Kutuphaneler yukleniyor...\n');
for lib = {'fl_lib','ee_lib','elec_lib','nesl_utility'}
    try
        load_system(lib{1});
        fprintf('    %-14s yuklendi\n', lib{1});
    catch
        fprintf('    %-14s yok (normal)\n', lib{1});
    end
end
fprintf('\n');

%% =========================================================================
%  2. KUTUPHANE YOLLARI
%% =========================================================================
fprintf('[2/6] Blok yollari tespit ediliyor...\n');

LIB.R    = tryLib({'fl_lib/Electrical/Electrical Elements/Resistor', ...
                   'ee_lib/Passive/Resistors/Resistor'}, 'Resistor');
LIB.C    = tryLib({'fl_lib/Electrical/Electrical Elements/Capacitor', ...
                   'ee_lib/Passive/Capacitors/Capacitor'}, 'Capacitor');
LIB.L    = tryLib({'fl_lib/Electrical/Electrical Elements/Inductor', ...
                   'ee_lib/Passive/Inductors/Inductor'}, 'Inductor');
LIB.GND  = tryLib({'fl_lib/Electrical/Electrical Elements/Electrical Reference', ...
                   'ee_lib/Connections/Electrical Reference'}, 'GND');
LIB.VDC  = tryLib({'ee_lib/Sources/Voltage Sources/DC Voltage Source', ...
                   'fl_lib/Electrical/Electrical Sources/DC Voltage Source'}, 'DC Vsrc');
LIB.CVDC = tryLib({'fl_lib/Electrical/Electrical Sources/Controlled Voltage Source', ...
                   'ee_lib/Sources/Voltage Sources/Controlled Voltage Source'}, 'Ctrl Vsrc');
LIB.VS   = tryLib({'fl_lib/Electrical/Electrical Sensors/Voltage Sensor', ...
                   'ee_lib/Sensors/Voltage Sensor'}, 'V Sensor');
LIB.IS   = tryLib({'fl_lib/Electrical/Electrical Sensors/Current Sensor', ...
                   'ee_lib/Sensors/Current Sensor'}, 'I Sensor');
LIB.SLV  = tryLib({'nesl_utility/Solver Configuration'}, 'Solver');
LIB.P2S  = tryLib({'nesl_utility/PS-Simulink Converter'}, 'PS->SL');
LIB.S2P  = tryLib({'nesl_utility/Simulink-PS Converter'}, 'SL->PS');

[LIB.SW, LIB.isSW]   = findSwitch();
[LIB.D,  LIB.isDiI]  = findDiode(LIB.SW);
fprintf('\n');

%% =========================================================================
%  3. PARAMETRELER
%% =========================================================================
fprintf('[3/6] Parametreler...\n');

Vin_n = 24; Vo = 24; fs = 100e3;
Ts = 1/fs;  D  = Vo/(Vin_n+Vo);  Rl = Vo^2/57.6;

assignin('base','Vin',    Vin_n);
assignin('base','D_sw',   D);
assignin('base','Ts_sw',  Ts);
assignin('base','Rload',  Rl);
assignin('base','L_v',    68e-6);
assignin('base','Cout_v', 22e-6);
assignin('base','Resr_v', 0.010);
assignin('base','Lin_v',  10e-6);
assignin('base','Cin_v',  1e-6);
assignin('base','Lcm_v',  5e-6);
assignin('base','Rsn_v',  10);
assignin('base','Csn_v',  100e-9);

VN={'v','V','vdc','Vdc','dc_voltage','amplitude','Amplitude','e','voltage'};
RN={'r','R','resistance','Resistance'};
LN={'l','L','inductance','Inductance'};
CN={'c','C','capacitance','Capacitance'};

fprintf('    Vin=%.0fV D=%.2f fs=%.0fkHz L=68uH Cout=22uF Rload=%.1fOhm\n\n', ...
        Vin_n,D,fs/1e3,Rl);

%% =========================================================================
%  4. MODEL + BLOKLAR
%% =========================================================================
fprintf('[4/6] Model ve bloklar...\n');

MDL = 'BuckBoost_24V';
if bdIsLoaded(MDL), close_system(MDL,0); end
new_system(MDL); open_system(MDL);
set_param(MDL,'StopTime','0.015','Solver','ode23t', ...
    'RelTol','1e-4','AbsTol','1e-6','MaxStep','1e-7','SimulationMode','normal');

% ── Blok konumlari ────────────────────────────────────────────────────────
Y1=200; Y2=400; Y3=530;
bp = struct( ...
    'Vin', [ 50,Y1-45, 110,Y1+45], ...
    'Lin', [155,Y1-35, 210,Y1+35], ...
    'Cin', [230,Y1-35, 270,Y1+35], ...
    'SW',  [315,Y1-60, 395,Y1+60], ...
    'Dct', [435,Y1-35, 490,Y1+35], ...
    'ILs', [540,Y1-25, 580,Y1+25], ...
    'Lmn', [600,Y1-35, 650,Y1+35], ...
    'Lcm', [670,Y1-35, 720,Y1+35], ...
    'Esr', [740,Y1-35, 790,Y1+35], ...
    'Co',  [810,Y1-35, 855,Y1+35], ...
    'RL',  [875,Y1-35, 930,Y1+35], ...
    'Rsn', [315,Y2-30, 375,Y2+30], ...
    'Csn', [395,Y2-30, 455,Y2+30], ...
    'PWM', [315,Y3-35, 435,Y3+35], ...
    'S2Pg',[245,Y3-25, 285,Y3+25], ...
    'GDV', [245,Y2-45, 300,Y2+45], ...
    'VMo', [935,Y1+70, 975,Y1+125],...
    'VMv', [315,270,   355,325],    ...
    'VMi', [230,270,   270,325],    ...
    'pVo', [1030,125,1070,165],     ...
    'pIL', [1030,195,1070,235],     ...
    'pVw', [1030,265,1070,305],     ...
    'pVi', [1030,335,1070,375],     ...
    'sVo', [1110,115,1170,175],     ...
    'sIL', [1110,185,1170,245],     ...
    'sVw', [1110,255,1170,315],     ...
    'sVi', [1110,325,1170,385],     ...
    'G1',  [ 50,Y1+100, 90,Y1+140],...
    'G2',  [930,Y1+100,970,Y1+140],...
    'SLV', [ 50,50,    180,90]);

AB = @(lib,nm,pos) add_block(lib,[MDL '/' nm],'Position',pos);

AB(LIB.VDC, 'Vin_src',     bp.Vin); setP(MDL,'Vin_src',    VN,'Vin');
AB(LIB.L,   'L_in_10uH',   bp.Lin); setP(MDL,'L_in_10uH',  LN,'Lin_v');
AB(LIB.C,   'C_in_1uF',    bp.Cin); setP(MDL,'C_in_1uF',   CN,'Cin_v');
AB(LIB.SW,  'MOSFET_N',    bp.SW);
if ~LIB.isSW
    setP(MDL,'MOSFET_N',{'Ron','r_on','on_resistance'},'0.01');
    setP(MDL,'MOSFET_N',{'Vth','v_th','gate_threshold'},'2.5');
end
AB(LIB.R,   'R_Snubber',   bp.Rsn); setP(MDL,'R_Snubber',  RN,'Rsn_v');
AB(LIB.C,   'C_Snubber',   bp.Csn); setP(MDL,'C_Snubber',  CN,'Csn_v');
AB(LIB.D,   'D_catch',     bp.Dct);
if ~LIB.isDiI
    setP(MDL,'D_catch',{'Vf','v_f','forward_voltage'},'0.3');
    setP(MDL,'D_catch',{'Ron','r_on'},'0.005');
end
AB(LIB.IS,  'CM_IL',       bp.ILs);
AB(LIB.L,   'L_main_68uH', bp.Lmn); setP(MDL,'L_main_68uH',LN,'L_v');
AB(LIB.L,   'L_CM_5uH',    bp.Lcm); setP(MDL,'L_CM_5uH',   LN,'Lcm_v');
AB(LIB.R,   'R_ESR',       bp.Esr); setP(MDL,'R_ESR',       RN,'Resr_v');
AB(LIB.C,   'C_out_22uF',  bp.Co);  setP(MDL,'C_out_22uF',  CN,'Cout_v');
AB(LIB.R,   'R_Load',      bp.RL);  setP(MDL,'R_Load',      RN,'Rload');

add_block('simulink/Sources/Pulse Generator',[MDL '/PWM_100kHz'], ...
    'Position',bp.PWM,'Period','Ts_sw', ...
    'PulseWidth',num2str(D*100),'Amplitude','1','PhaseDelay','0');

AB(LIB.S2P, 'SL2PS_gate',  bp.S2Pg);
AB(LIB.CVDC,'Gate_Driver',  bp.GDV);
AB(LIB.VS,  'VM_Vout',     bp.VMo);
AB(LIB.VS,  'VM_Vsw',      bp.VMv);
AB(LIB.VS,  'VM_Vin',      bp.VMi);
AB(LIB.P2S, 'PS2SL_Vout',  bp.pVo);
AB(LIB.P2S, 'PS2SL_IL',    bp.pIL);
AB(LIB.P2S, 'PS2SL_Vsw',   bp.pVw);
AB(LIB.P2S, 'PS2SL_Vin',   bp.pVi);

sc_nm  = {'Sc_Vout','Sc_IL','Sc_Vsw','Sc_Vin'};
sc_pos = {bp.sVo,bp.sIL,bp.sVw,bp.sVi};
sc_ttl = {'Vout [V]','I_L [A]','Vsw [V] Snubber','Vin_filt [V]'};
for k=1:4
    add_block('simulink/Sinks/Scope',[MDL '/' sc_nm{k}], ...
        'Position',sc_pos{k},'NumInputPorts','1');
    try; set_param([MDL '/' sc_nm{k}],'Title',sc_ttl{k}); catch; end
end

AB(LIB.GND,'GND_in', bp.G1);
AB(LIB.GND,'GND_out',bp.G2);
add_block(LIB.SLV,[MDL '/Solver_Config'],'Position',bp.SLV);

fprintf('    Bloklar OK.\n\n');

%% =========================================================================
%  5. BAGLANTILARI YAP  — Port Handle Yontemi (surumden bagimsiz)
%% =========================================================================
fprintf('[5/6] Baglantılar yapiliyor...\n');

% Port handle'larini topla
PH = struct();
blkNames = {'Vin_src','L_in_10uH','C_in_1uF','MOSFET_N','R_Snubber', ...
            'C_Snubber','D_catch','CM_IL','L_main_68uH','L_CM_5uH', ...
            'R_ESR','C_out_22uF','R_Load','Gate_Driver','VM_Vout', ...
            'VM_Vsw','VM_Vin','PS2SL_Vout','PS2SL_IL','PS2SL_Vsw', ...
            'PS2SL_Vin','SL2PS_gate','PWM_100kHz','GND_in','GND_out', ...
            'Solver_Config','Sc_Vout','Sc_IL','Sc_Vsw','Sc_Vin'};
for k = 1:numel(blkNames)
    PH.(blkNames{k}) = get_param([MDL '/' blkNames{k}],'PortHandles');
end

% MOSFET port tespiti (G/D/S hangi LConn/RConn?)
[sw_G, sw_D, sw_S] = detectSwitchPorts(MDL, 'MOSFET_N', LIB.isSW);
fprintf('    MOSFET -> G=%s  D=%s  S=%s\n', ...
        portStr(sw_G), portStr(sw_D), portStr(sw_S));

% Baglantı fonksiyonu: handle kullanir, hata mesaji verir
function ok = conn(mdl, h1, h2, desc)
    ok = false;
    try
        add_line(mdl, h1, h2);
        ok = true;
    catch e
        fprintf('    [HATA] %s\n           %s\n', desc, e.message);
    end
end

fprintf('    Giris EMI filtresi...\n');
conn(MDL, PH.Vin_src.LConn(1),    PH.L_in_10uH.LConn(1),  'Vin+ -> Lin+');
conn(MDL, PH.Vin_src.RConn(1),    PH.GND_in.LConn(1),     'Vin- -> GND');
conn(MDL, PH.L_in_10uH.RConn(1),  PH.C_in_1uF.LConn(1),  'Lin- -> Cin+');
conn(MDL, PH.L_in_10uH.RConn(1),  sw_D,                   'Lin- -> SW_D');
conn(MDL, PH.C_in_1uF.RConn(1),   PH.GND_in.LConn(1),    'Cin- -> GND');

fprintf('    Switch node...\n');
conn(MDL, sw_S,                    PH.D_catch.LConn(1),    'SW_S -> Dct_p');
conn(MDL, sw_S,                    PH.CM_IL.LConn(1),      'SW_S -> CM_IL+');
conn(MDL, sw_S,                    PH.C_Snubber.RConn(1),  'SW_S -> Csn-');
conn(MDL, PH.D_catch.RConn(1),    PH.GND_in.LConn(1),    'Dct_n -> GND');

fprintf('    Ana guc yolu...\n');
conn(MDL, PH.CM_IL.RConn(1),      PH.L_main_68uH.LConn(1),'IL- -> Lmn+');
conn(MDL, PH.L_main_68uH.RConn(1),PH.L_CM_5uH.LConn(1),  'Lmn- -> Lcm+');
conn(MDL, PH.L_CM_5uH.RConn(1),   PH.R_ESR.LConn(1),     'Lcm- -> Resr+');
conn(MDL, PH.R_ESR.RConn(1),      PH.C_out_22uF.LConn(1), 'Resr- -> Co+');
conn(MDL, PH.R_ESR.RConn(1),      PH.R_Load.LConn(1),     'Resr- -> RL+');
conn(MDL, PH.R_ESR.RConn(1),      PH.VM_Vout.LConn(1),    'Resr- -> VMo+');
conn(MDL, PH.C_out_22uF.RConn(1), PH.GND_out.LConn(1),   'Co- -> GND');
conn(MDL, PH.R_Load.RConn(1),     PH.GND_out.LConn(1),   'RL- -> GND');

% VM_Vout negatif terminal
if numel(PH.VM_Vout.LConn) >= 2
    conn(MDL, PH.VM_Vout.LConn(2), PH.GND_out.LConn(1), 'VMo- -> GND (LConn2)');
elseif ~isempty(PH.VM_Vout.RConn)
    conn(MDL, PH.VM_Vout.RConn(1), PH.GND_out.LConn(1), 'VMo- -> GND (RConn1)');
end

fprintf('    Snubber...\n');
conn(MDL, sw_D,                    PH.R_Snubber.LConn(1), 'SW_D -> Rsn+');
conn(MDL, PH.R_Snubber.RConn(1),  PH.C_Snubber.LConn(1), 'Rsn- -> Csn+');

fprintf('    Gate / PWM...\n');
conn(MDL, PH.PWM_100kHz.Outport(1), PH.SL2PS_gate.Inport(1), 'PWM -> SL2PS');

% SL2PS cikisi: Outport veya RConn olabilir
if ~isempty(PH.SL2PS_gate.Outport)
    conn(MDL, PH.SL2PS_gate.Outport(1), PH.Gate_Driver.Inport(1), 'SL2PS -> GDV');
else
    conn(MDL, PH.SL2PS_gate.RConn(1),   PH.Gate_Driver.Inport(1), 'SL2PS -> GDV (RConn)');
end

conn(MDL, PH.Gate_Driver.LConn(1), sw_G,               'GDV+ -> Gate');
conn(MDL, PH.Gate_Driver.RConn(1), PH.GND_in.LConn(1),'GDV- -> GND');

fprintf('    Vsw olcucu...\n');
conn(MDL, sw_D,      PH.VM_Vsw.LConn(1),  'SW_D -> VMv+');
if numel(PH.VM_Vsw.LConn) >= 2
    conn(MDL, sw_S,  PH.VM_Vsw.LConn(2),  'SW_S -> VMv- (LConn2)');
elseif ~isempty(PH.VM_Vsw.RConn)
    conn(MDL, sw_S,  PH.VM_Vsw.RConn(1),  'SW_S -> VMv- (RConn1)');
end

fprintf('    Vin filtre olcucu...\n');
conn(MDL, PH.C_in_1uF.LConn(1),   PH.VM_Vin.LConn(1),  'Cin+ -> VMi+');
if numel(PH.VM_Vin.LConn) >= 2
    conn(MDL, PH.GND_in.LConn(1), PH.VM_Vin.LConn(2),  'GND -> VMi- (LConn2)');
elseif ~isempty(PH.VM_Vin.RConn)
    conn(MDL, PH.GND_in.LConn(1), PH.VM_Vin.RConn(1),  'GND -> VMi- (RConn1)');
end

fprintf('    PS->SL -> Scope...\n');
% Sensor PS cikislari
vout_ps = getSensorOut(PH.VM_Vout);
il_ps   = getSensorOut(PH.CM_IL);
vsw_ps  = getSensorOut(PH.VM_Vsw);
vin_ps  = getSensorOut(PH.VM_Vin);

% PS2SL girisleri
ps2sl_in  = @(nm) getPS2SLin(PH.(nm));
ps2sl_out = @(nm) PH.(nm).Outport(1);

conn(MDL, vout_ps,                   ps2sl_in('PS2SL_Vout'),   'VMo_V -> PS2SL_Vout');
conn(MDL, ps2sl_out('PS2SL_Vout'),   PH.Sc_Vout.Inport(1),    'PS2SL_Vout -> Sc_Vout');

conn(MDL, il_ps,                     ps2sl_in('PS2SL_IL'),     'CM_IL_I -> PS2SL_IL');
conn(MDL, ps2sl_out('PS2SL_IL'),     PH.Sc_IL.Inport(1),      'PS2SL_IL -> Sc_IL');

conn(MDL, vsw_ps,                    ps2sl_in('PS2SL_Vsw'),    'VMv_V -> PS2SL_Vsw');
conn(MDL, ps2sl_out('PS2SL_Vsw'),    PH.Sc_Vsw.Inport(1),     'PS2SL_Vsw -> Sc_Vsw');

conn(MDL, vin_ps,                    ps2sl_in('PS2SL_Vin'),    'VMi_V -> PS2SL_Vin');
conn(MDL, ps2sl_out('PS2SL_Vin'),    PH.Sc_Vin.Inport(1),     'PS2SL_Vin -> Sc_Vin');

fprintf('    Solver...\n');
conn(MDL, PH.Solver_Config.RConn(1), PH.GND_in.LConn(1), 'Solver -> GND');

fprintf('    Baglantılar tamamlandi.\n\n');

%% =========================================================================
%  6. KAYDET
%% =========================================================================
fprintf('[6/6] Kaydediliyor...\n');
out = fullfile(fileparts(mfilename('fullpath')), [MDL '.slx']);
save_system(MDL, out);

fprintf('\n=============================================================\n');
fprintf('  BASARILI!  %s.slx olusturuldu.\n', MDL);
fprintf('  %s\n', out);
fprintf('=============================================================\n\n');
fprintf('  >> sim(''%s'')             Calistir\n', MDL);
fprintf('  >> Vin=12; sim(''%s'')     Boost modu\n', MDL);
fprintf('  >> Vin=36; sim(''%s'')     Buck modu\n', MDL);
fprintf('=============================================================\n');


%% #########################################################################
%%  YEREL FONKSIYONLAR  (script kodundan SONRA olmali)
%% #########################################################################

% ── tryLib ────────────────────────────────────────────────────────────────
function lib = tryLib(candidates, label)
    lib = '';
    for k = 1:numel(candidates)
        try
            get_param(candidates{k},'ObjectParameters');
            lib = candidates{k};
            fprintf('    %-14s -> %s\n', label, candidates{k});
            return;
        catch; end
    end
    error('"%s" bulunamadi! Denenen: %s', label, strjoin(candidates,' | '));
end

% ── setP ──────────────────────────────────────────────────────────────────
function setP(mdl, blkName, candidates, val)
    blkPath = [mdl '/' blkName];
    for k = 1:numel(candidates)
        try; set_param(blkPath, candidates{k}, val); return; catch; end
    end
end

% ── findSwitch ────────────────────────────────────────────────────────────
function [path, isSwitch] = findSwitch()
    isSwitch = false;
    m = {'ee_lib/Semiconductors & Converters/Power Semiconductors/N-Channel MOSFET', ...
         'fl_lib/Electrical/Semiconductors & Converters/MOSFET', ...
         'elec_lib/Power Semiconductors/MOSFET'};
    for k=1:numel(m)
        try; get_param(m{k},'ObjectParameters'); path=m{k};
            fprintf('    %-14s -> %s\n','MOSFET',path); return; catch; end
    end
    s = {'fl_lib/Electrical/Electrical Elements/Controlled Switch (SPST)'};
    for k=1:numel(s)
        try; get_param(s{k},'ObjectParameters'); path=s{k}; isSwitch=true;
            fprintf('    %-14s -> %s\n','Switch(fb)',path); return; catch; end
    end
    error('MOSFET veya Switch bulunamadi!');
end

% ── findDiode ─────────────────────────────────────────────────────────────
function [path, isIdeal] = findDiode(fallback)
    isIdeal = false;
    d = {'ee_lib/Semiconductors & Converters/Power Semiconductors/Diode', ...
         'fl_lib/Electrical/Semiconductors & Converters/Diode', ...
         'elec_lib/Power Semiconductors/Diode'};
    for k=1:numel(d)
        try; get_param(d{k},'ObjectParameters'); path=d{k};
            fprintf('    %-14s -> %s\n','Diode',path); return; catch; end
    end
    path=fallback; isIdeal=true;
    fprintf('    %-14s -> switch olarak kullanılıyor\n','Diode(ideal)');
end

% ── detectSwitchPorts: MOSFET G/D/S handle'larini tespit eder ─────────────
function [hG, hD, hS] = detectSwitchPorts(mdl, blkNm, isSW)
    ph = get_param([mdl '/' blkNm], 'PortHandles');
    if isSW
        % Controlled Switch (SPST): LConn=Control, p=+, n=-
        hG = ph.LConn(1);
        hD = ph.LConn(end);
        hS = ph.RConn(1);
    else
        % MOSFET: tipik durum G=LConn(1), D=RConn(1), S=RConn(2)
        % Ama sürüme göre değişebilir — hepsini dene
        nL = numel(ph.LConn); nR = numel(ph.RConn);
        if nL >= 1 && nR >= 2
            hG = ph.LConn(1); hD = ph.RConn(1); hS = ph.RConn(2);
        elseif nL >= 3
            hG = ph.LConn(1); hD = ph.LConn(2); hS = ph.LConn(3);
        elseif nL >= 1 && nR >= 1
            hG = ph.LConn(1); hD = ph.LConn(1); hS = ph.RConn(1);
        else
            error('MOSFET port yapisi taninamadi! LConn=%d RConn=%d', nL, nR);
        end
    end
end

% ── getSensorOut: Sensor blogunun PS sinyal cikisini bul ──────────────────
function h = getSensorOut(ph)
    % Outport varsa kullan, yoksa RConn'un son elemanini dene
    if isfield(ph,'Outport') && ~isempty(ph.Outport)
        h = ph.Outport(end);
    elseif isfield(ph,'RConn') && numel(ph.RConn) >= 2
        h = ph.RConn(end);
    else
        h = ph.RConn(1);
    end
end

% ── getPS2SLin: PS-Simulink Converter giris portunu bul ──────────────────
function h = getPS2SLin(ph)
    if isfield(ph,'Inport') && ~isempty(ph.Inport)
        h = ph.Inport(1);
    elseif isfield(ph,'LConn') && ~isempty(ph.LConn)
        h = ph.LConn(1);
    end
end

% ── portStr: Handle'i okunabilir stringe cevir ────────────────────────────
function s = portStr(h)
    try; bi = get_param(h,'BlockIndex'); s=sprintf('h(%d)',bi); catch; s='?'; end
end

% ── conn: Guvenli add_line, hata mesaji ile ───────────────────────────────
function ok = conn(mdl, h1, h2, desc)
    ok = false;
    try
        add_line(mdl, h1, h2);
        ok = true;
    catch e
        fprintf('    [!] %s\n        %s\n', desc, e.message);
    end
end
