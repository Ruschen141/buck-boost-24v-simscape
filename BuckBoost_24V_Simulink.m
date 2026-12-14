%% =========================================================================
%  BuckBoost_24V_Simulink.m
%  =========================================================================
%  Buck-Boost 24V Converter — Simscape Electrical Simulink Modeli
%
%  Cikis       : 24 V
%  Giris       : 12 — 36 V  (Vin degiskeni ile ayarlanir)
%  fs          : 100 kHz
%  Toploji     : Non-inverting Buck-Boost (4 quadrant MOSFET)
%
%  EMI/EMC yapilari:
%    1. Giris LC filtresi    (L=10uH, C=1uF)
%    2. MOSFET R-C Snubber   (R=10 Ohm, C=100nF)
%    3. Common-Mode bogma    (L=5uH)
%    4. Low-ESR cikis C      (22uF, ESR=10mOhm)
%    5. Yildiz toprak (GND)
%
%  Gereksinim: Simscape + Simscape Electrical
%  Kullanim  :
%    >> Vin = 24;   % workspace'e girin
%    >> BuckBoost_24V_Simulink
%  =========================================================================

clear; clc;
disp('==========================================================');
disp('  Buck-Boost 24V — Simulink Model Olusturucu');
disp('==========================================================');

%% ────────────────────────────────────────────────────────────
%  1. TASARIM PARAMETRELERI
%% ────────────────────────────────────────────────────────────

% Kullanici tarafindan degistirilebilir
Vin_val      = 24;          % [V]  Giris gerilimi (12-36V arasi)
Vout_ref     = 24;          % [V]  Hedef cikis
fs           = 100e3;       % [Hz] Anahtarlama frekansi
Ts_val       = 1/fs;        % [s]  Periyot

% Gorev dongusu  (Buck-Boost ideal: D = Vout/(Vin+Vout))
D_val        = Vout_ref / (Vin_val + Vout_ref);

% Guc/yuk
Pout         = 57.6;        % [W]
Rload_val    = Vout_ref^2 / Pout;   % ~10 Ohm

% Ana enduktor (CCM icin L > (1-D)^2*R/(2*fs) = 1.25uH; biz 68uH aliyoruz)
L_main_val   = 68e-6;       % [H]
Cout_val     = 22e-6;       % [F]  Low-ESR
R_esr_val    = 0.010;       % [Ohm] ESR

% EMI bilesenleri
L_in_val     = 10e-6;       % [H]  Giris EMI filtre bobini
C_in_val     = 1e-6;        % [F]  Giris EMI filtre C
L_cm_val     = 5e-6;        % [H]  CM bogma bobini
R_sn_val     = 10;          % [Ohm] Snubber R
C_sn_val     = 100e-9;      % [F]  Snubber C

% Simülasyon
t_stop_val   = 0.015;       % [s]  15 ms

% Workspace'e aktar
assignin('base','Vin',       Vin_val);
assignin('base','D_duty',    D_val);
assignin('base','Rload',     Rload_val);
assignin('base','L_main',    L_main_val);
assignin('base','Cout',      Cout_val);
assignin('base','R_esr',     R_esr_val);
assignin('base','L_in',      L_in_val);
assignin('base','C_in',      C_in_val);
assignin('base','L_cm',      L_cm_val);
assignin('base','R_sn',      R_sn_val);
assignin('base','C_sn',      C_sn_val);
assignin('base','Ts_sw',     Ts_val);

fprintf('Vin=%.0fV | Vout=%.0fV | D=%.3f (%.1f%%) | fs=%.0fkHz\n',...
    Vin_val, Vout_ref, D_val, D_val*100, fs/1e3);
fprintf('L=%.0fuH | Cout=%.0fuF | Rload=%.1f Ohm | Pout=%.1fW\n\n',...
    L_main_val*1e6, Cout_val*1e6, Rload_val, Pout);

%% ────────────────────────────────────────────────────────────
%  2. MODEL OLUSTUR
%% ────────────────────────────────────────────────────────────
mdl = 'BuckBoost_24V';
if bdIsLoaded(mdl), close_system(mdl,0); end
new_system(mdl);
open_system(mdl);

set_param(mdl,...
    'StopTime',       num2str(t_stop_val),...
    'Solver',         'ode23t',...          % Stiff cozucu — anahtarlamali devreler icin ideal
    'RelTol',         '1e-4',...
    'AbsTol',         '1e-6',...
    'MaxStep',        '1e-7',...            % 0.1 us
    'SimulationMode', 'normal',...
    'SaveOutput',     'on');

% ────── BLOK POZISYONLARI (Yatay akis: Sol → Sag) ──────────
%
%  Katman 1 (ana guc yolu):
%  [Vin] → [L_in//C_in] → [MOSFET] → [L_main] → [D_catch] → [L_CM] → [R_ESR+Cout//Rload]
%
%  Katman 2 (kontrol + snubber):
%  [PWM] → [GateDrv] → MOSFET.Gate
%  [Snubber R-C] || MOSFET
%
%  Katman 3 (olcum + scope):
%  Scope_Vout, Scope_IL, Scope_Vsw, Scope_Vin
%
Y1 = 150;   % Guc yolu Y merkezi
Y2 = 330;   % Kontrol / Snubber Y
Y3 = 480;   % Scope Y

blk = @(lib,nm,pos) add_block(lib,[mdl '/' nm],'Position',pos);
blk_p = @(lib,nm,pos,varargin) add_block(lib,[mdl '/' nm],'Position',pos,varargin{:});

disp('  [1/6] Kaynak ve giris filtresi...');

% DC Kaynak
add_block('fl_lib/Electrical/Electrical Sources/DC Voltage Source',...
    [mdl '/Vin_src'], 'Position',[30 Y1-40 90 Y1+40], 'v','Vin');

% Giris filtre L
add_block('fl_lib/Electrical/Electrical Elements/Inductor',...
    [mdl '/L_in'],    'Position',[130 Y1-30 190 Y1+30], 'l','L_in');

% Giris filtre C (L_in ile paralel, kisa cizgi)
add_block('fl_lib/Electrical/Electrical Elements/Capacitor',...
    [mdl '/C_in'],    'Position',[200 Y1-30 250 Y1+30], 'c','C_in');

disp('  [2/6] MOSFET, Snubber...');

% MOSFET
add_block('fl_lib/Electrical/Semiconductors & Converters/MOSFET',...
    [mdl '/MOSFET'],  'Position',[310 Y1-55 390 Y1+55],...
    'Ron','0.01','Vth','2.5');

% Snubber R
add_block('fl_lib/Electrical/Electrical Elements/Resistor',...
    [mdl '/R_snubber'],'Position',[310 Y2-30 370 Y2+30],'r','R_sn');

% Snubber C
add_block('fl_lib/Electrical/Electrical Elements/Capacitor',...
    [mdl '/C_snubber'],'Position',[400 Y2-30 460 Y2+30],'c','C_sn');

disp('  [3/6] Ana enduktor ve diyot...');

% Ana Enduktor
add_block('fl_lib/Electrical/Electrical Elements/Inductor',...
    [mdl '/L_main'],  'Position',[450 Y1-30 510 Y1+30],'l','L_main');

% Serbest donen Schottky Diyot
add_block('fl_lib/Electrical/Semiconductors & Converters/Diode',...
    [mdl '/D_catch'], 'Position',[560 Y1-30 620 Y1+30],'Vf','0.3','Ron','0.005');

disp('  [4/6] CM bogma + cikis filtresi + yuk...');

% Common-Mode bogma bobini
add_block('fl_lib/Electrical/Electrical Elements/Inductor',...
    [mdl '/L_CM'],    'Position',[670 Y1-30 730 Y1+30],'l','L_cm');

% ESR
add_block('fl_lib/Electrical/Electrical Elements/Resistor',...
    [mdl '/R_esr'],   'Position',[780 Y1-30 830 Y1+30],'r','R_esr');

% Cikis Kapasitoru
add_block('fl_lib/Electrical/Electrical Elements/Capacitor',...
    [mdl '/C_out'],   'Position',[880 Y1-30 930 Y1+30],'c','Cout');

% Yuk
add_block('fl_lib/Electrical/Electrical Elements/Resistor',...
    [mdl '/R_load'],  'Position',[980 Y1-30 1040 Y1+30],'r','Rload');

disp('  [5/6] Kontrol, olcum ve scope...');

% PWM Pulse Generator
add_block('simulink/Sources/Pulse Generator',...
    [mdl '/PWM'],'Position',[310 Y2+80 430 Y2+140],...
    'Period','Ts_sw','PulseWidth',num2str(D_val*100),'Amplitude','1','PhaseDelay','0');

% Simulink→PS donusturucu (PWM gate icin)
add_block('nesl_utility/Simulink-PS Converter',...
    [mdl '/SL2PS_gate'],'Position',[250 Y2+85 290 Y2+135]);

% Gate surucu (Controlled Voltage Source)
add_block('fl_lib/Electrical/Electrical Sources/Controlled Voltage Source',...
    [mdl '/Gate_V'],'Position',[250 Y2-40 300 Y2+40]);

% Voltaj olcumleri
add_block('fl_lib/Electrical/Electrical Sensors/Voltage Sensor',...
    [mdl '/VM_Vout'],'Position',[990 Y1+60 1040 Y1+120]);
add_block('fl_lib/Electrical/Electrical Sensors/Voltage Sensor',...
    [mdl '/VM_Vsw'], 'Position',[310 Y2-120 360 Y2-70]);
add_block('fl_lib/Electrical/Electrical Sensors/Voltage Sensor',...
    [mdl '/VM_Vin'], 'Position',[200 Y2-120 250 Y2-70]);

% Akim olcumleri
add_block('fl_lib/Electrical/Electrical Sensors/Current Sensor',...
    [mdl '/CM_IL'],  'Position',[450 Y1-20 500 Y1+20]);

% PS→SL donusturuculer
for nm = {'PS2SL_Vout','PS2SL_Vsw','PS2SL_Vin','PS2SL_IL'}
    add_block('nesl_utility/PS-Simulink Converter',...
        [mdl '/' nm{1}],'Position',[1050 10 1090 50]);
end

% Scopelar
add_block('simulink/Sinks/Scope',[mdl '/Scope_Vout'],...
    'Position',[1150 Y3-20 1210 Y3+20],...
    'NumInputPorts','1');
add_block('simulink/Sinks/Scope',[mdl '/Scope_IL'],...
    'Position',[1150 Y3+60 1210 Y3+100],...
    'NumInputPorts','1');
add_block('simulink/Sinks/Scope',[mdl '/Scope_Vsw'],...
    'Position',[1150 Y3+140 1210 Y3+180],...
    'NumInputPorts','1');
add_block('simulink/Sinks/Scope',[mdl '/Scope_Vin'],...
    'Position',[1150 Y3+220 1210 Y3+260],...
    'NumInputPorts','1');

% GND Referanslari
add_block('fl_lib/Electrical/Electrical Elements/Electrical Reference',...
    [mdl '/GND1'],'Position',[30  Y1+100 70  Y1+140]);
add_block('fl_lib/Electrical/Electrical Elements/Electrical Reference',...
    [mdl '/GND2'],'Position',[1040 Y1+100 1080 Y1+140]);

% Simscape Solver Configuration
add_block('nesl_utility/Solver Configuration',...
    [mdl '/SolverCfg'],'Position',[30 Y1-200 160 Y1-160]);

%% ────────────────────────────────────────────────────────────
%  3. BAGLANTILARI YAP
%% ────────────────────────────────────────────────────────────
disp('  [6/6] Baglantılar yapiliyor...');

AL = @(s,d) add_line(mdl,s,d,'autorouting','smart');

% Vin+ → L_in → C_in (paralel) → MOSFET Drain
AL('Vin_src/+', 'L_in/+');
AL('L_in/-',    'C_in/+');
AL('L_in/-',    'MOSFET/D');
AL('C_in/-',    'GND1/~');
AL('Vin_src/-', 'GND1/~');

% MOSFET Source → L_main → D_catch
AL('MOSFET/S',  'L_main/+');

% D_catch katot → GND (Buck-Boost topolojisi)
AL('D_catch/n', 'GND1/~');
AL('D_catch/p', 'MOSFET/S');  % Diyot anot = switch node (paralel)

% L_main → L_CM → R_esr → C_out // R_load → GND2
AL('L_main/-',  'L_CM/+');
AL('L_CM/-',    'R_esr/+');
AL('R_esr/-',   'C_out/+');
AL('R_esr/-',   'R_load/+');
AL('C_out/-',   'GND2/~');
AL('R_load/-',  'GND2/~');

% Snubber (MOSFET Drain-Source paralel)
AL('MOSFET/D',  'R_snubber/+');
AL('R_snubber/-','C_snubber/+');
AL('C_snubber/-','MOSFET/S');

% Gate surucu
AL('PWM/1',      'SL2PS_gate/1');
AL('SL2PS_gate/1','Gate_V/+');
AL('Gate_V/+',   'MOSFET/G');
AL('Gate_V/-',   'GND1/~');

% Olcumler
AL('R_load/+', 'VM_Vout/+'); AL('VM_Vout/-','GND2/~');
AL('MOSFET/D', 'VM_Vsw/+');  AL('VM_Vsw/-', 'MOSFET/S');
AL('C_in/+',   'VM_Vin/+');  AL('VM_Vin/-', 'GND1/~');
AL('L_main/+', 'CM_IL/+');   AL('CM_IL/-',  'D_catch/p');

% PS → SL → Scope
AL('VM_Vout/V',  'PS2SL_Vout/1'); AL('PS2SL_Vout/1','Scope_Vout/1');
AL('CM_IL/I',    'PS2SL_IL/1');   AL('PS2SL_IL/1',  'Scope_IL/1');
AL('VM_Vsw/V',   'PS2SL_Vsw/1');  AL('PS2SL_Vsw/1', 'Scope_Vsw/1');
AL('VM_Vin/V',   'PS2SL_Vin/1');  AL('PS2SL_Vin/1', 'Scope_Vin/1');

% Simscape Solver
add_line(mdl,'SolverCfg/RConn1','GND1/~','autorouting','smart');

%% ────────────────────────────────────────────────────────────
%  4. ETIKETLER
%% ────────────────────────────────────────────────────────────
set_param([mdl '/Vin_src'],    'Name','Vin_12-36V');
set_param([mdl '/L_in'],       'Name','L_in_10uH_EMI');
set_param([mdl '/C_in'],       'Name','C_in_1uF_EMI');
set_param([mdl '/MOSFET'],     'Name','MOSFET_N_100kHz');
set_param([mdl '/R_snubber'],  'Name','R_Snubber_10ohm');
set_param([mdl '/C_snubber'],  'Name','C_Snubber_100nF');
set_param([mdl '/L_main'],     'Name','L_main_68uH_CCM');
set_param([mdl '/D_catch'],    'Name','D_Schottky_CatchDiode');
set_param([mdl '/L_CM'],       'Name','L_CM_5uH_CommonMode');
set_param([mdl '/R_esr'],      'Name','R_ESR_10mOhm');
set_param([mdl '/C_out'],      'Name','C_out_22uF_LowESR');
set_param([mdl '/R_load'],     'Name','R_Load_10ohm_57W');
set_param([mdl '/PWM'],        'Name','PWM_Gen_100kHz');

% Scope baslik
set_param([mdl '/Scope_Vout'],'Title','Vout — Cikis Gerilimi (24V)');
set_param([mdl '/Scope_IL'],  'Title','I_L — Enduktor Akimi (CCM)');
set_param([mdl '/Scope_Vsw'], 'Title','Vsw — MOSFET Anahtarlama (Snubber)');
set_param([mdl '/Scope_Vin'], 'Title','Vin_filt — Giris EMI Filtre Cikisi');

%% ────────────────────────────────────────────────────────────
%  5. KAYDET
%% ────────────────────────────────────────────────────────────
save_system(mdl, fullfile(fileparts(mfilename('fullpath')),[mdl '.slx']));
fprintf('\n  Model kaydedildi: %s.slx\n', mdl);
fprintf('  Simülasyon icin: sim(''%s'') veya Simulink''ten Run\n\n', mdl);

fprintf('  Giris gerilimi degistirmek icin:\n');
fprintf('    Vin = 12; sim(''%s'')  %% Boost modu\n', mdl);
fprintf('    Vin = 36; sim(''%s'')  %% Buck modu\n\n', mdl);
disp('==========================================================');
