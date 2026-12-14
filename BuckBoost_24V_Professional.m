%% =========================================================================
%  BuckBoost_24V_Professional.m
%  =========================================================================
%  Açıklama : Simscape Electrical kullanarak profesyonel bir Buck-Boost
%              dönüştürücü modeli oluşturur.
%
%  Özellikler:
%    - Çıkış Gerilimi : Vout = 24 V
%    - Giriş Gerilimi : Vin  = 12 … 36 V (workspace değişkeni ile)
%    - Anahtarlama Frek.: fs  = 100 kHz
%    - EMI/EMC Yapıları:
%        * Giriş LC filtresi      (Conducted EMI bastırma)
%        * MOSFET R-C Snubber     (Voltage spike sönümleme)
%        * Common-Mode Boğma Bobini (Radiated EMI bastırma)
%        * Düşük-ESR çıkış kapasitörü (Ripple azaltma)
%    - Scope Blokları:
%        * Vout (çıkış gerilimi)  - Transient + Steady-state
%        * IL   (endüktör akımı)
%        * Vsw  (MOSFET anahtarlama gerilimi)
%        * Vin_filtered (filtre sonrası giriş)
%
%  Kullanım:
%    >> Vin = 24;   % Workspace'e giriş gerilimini girin (12-36 V arası)
%    >> BuckBoost_24V_Professional
%    >> sim('BuckBoost_24V')   % Modeli çalıştır
%
%  NOT: Simscape ve Simscape Electrical toolbox gereklidir.
%% =========================================================================

clear; clc;
fprintf('==============================================\n');
fprintf(' Buck-Boost 24V Dönüştürücü - Model Oluşturucu\n');
fprintf('==============================================\n\n');

%% ------ 1. MODEL PARAMETRELERI ------------------------------------------
% Bu değerleri değiştirerek tasarımı ayarlayabilirsiniz.

% Giriş gerilimi (12-36V arası değiştirin)
Vin_val     = 24;       % [V]   Nominal giriş gerilimi

% Dönüştürücü parametreleri
Vout_ref    = 24;       % [V]   Hedef çıkış gerilimi
fs          = 100e3;    % [Hz]  Anahtarlama frekansı (100 kHz)
Ts          = 1/fs;     % [s]   Anahtarlama periyodu

% Görev döngüsü hesabı (Ideal Buck-Boost: D = Vout/(Vin+Vout))
D_nom       = Vout_ref / (Vin_val + Vout_ref);
fprintf('Nominal Görev Döngüsü (D): %.3f\n', D_nom);

% Yük
Pout        = 57.6;     % [W]   Çıkış gücü (24V × 2.4A)
Rload       = Vout_ref^2 / Pout;  % ≈ 10 Ω

% Ana endüktör (CCM için: L > (1-D)^2*Rload / (2*fs))
L_main_val  = 68e-6;    % [H]   68 µH

% Çıkış kapasitörü (ripple < 1%: Cout > D/(fs*Rload*0.01))
Cout_val    = 22e-6;    % [F]   22 µF (low-ESR elektrolitik)

% --- EMI/EMC Bileşen Değerleri ---
L_in_val    = 10e-6;    % [H]   Giriş filtre bobini (10 µH)
C_in_val    = 1e-6;     % [F]   Giriş filtre kapasitörü (1 µF)
L_cm_val    = 5e-6;     % [H]   Common-mode boğma bobini (5 µH)
R_sn_val    = 10;       % [Ω]   Snubber direnci
C_sn_val    = 100e-9;   % [F]   Snubber kapasitörü (100 nF)
R_esr_val   = 0.01;     % [Ω]   Çıkış kapasitör ESR (10 mΩ)

% Simülasyon süresi
t_transient = 0.001;    % [s]  1 ms - Geçici hal için
t_steady    = 0.01;     % [s]  10 ms - Sürekli hal için

% Workspace'e aktar
assignin('base', 'Vin',         Vin_val);
assignin('base', 'D_nom',       D_nom);
assignin('base', 'Rload_val',   Rload);
assignin('base', 'L_main_val',  L_main_val);
assignin('base', 'Cout_val',    Cout_val);
assignin('base', 'L_in_val',    L_in_val);
assignin('base', 'C_in_val',    C_in_val);
assignin('base', 'L_cm_val',    L_cm_val);
assignin('base', 'R_sn_val',    R_sn_val);
assignin('base', 'C_sn_val',    C_sn_val);
assignin('base', 'R_esr_val',   R_esr_val);

fprintf('Yük Direnci: %.1f Ω\n', Rload);
fprintf('Anahtarlama Frekansı: %.0f kHz\n', fs/1000);
fprintf('Ana Endüktör: %.0f µH\n', L_main_val*1e6);
fprintf('Çıkış Kapasitörü: %.0f µF\n', Cout_val*1e6);
fprintf('\nModel oluşturuluyor...\n');

%% ------ 2. MODEL OLUŞTUR -------------------------------------------------
mdlName = 'BuckBoost_24V';

% Varsa eski modeli kapat ve sil
if bdIsLoaded(mdlName)
    close_system(mdlName, 0);
end

new_system(mdlName);
open_system(mdlName);

% Model temel ayarları
set_param(mdlName, ...
    'StopTime',         num2str(t_steady), ...
    'Solver',           'ode23t', ...
    'RelTol',           '1e-4', ...
    'AbsTol',           '1e-6', ...
    'MaxStep',          '1e-7', ...       % 0.1 µs - fs/1000 ile uyumlu
    'StartTime',        '0', ...
    'SimulationMode',   'normal', ...
    'SaveOutput',       'on');

% Arka plan rengini koyu yap (profesyonel görünüm)
set_param(mdlName, 'ScreenColor', 'white');

%% ------ 3. BLOK DÜZENI (Yatay akış: Sol → Sağ) --------------------------
%
%  Düzen Şeması (yatay):
%  ┌──────┐  ┌────┐  ┌────┐  ┌───────────┐  ┌──────────┐  ┌─────┐  ┌─────┐  ┌──────┐
%  │  Vin │→ │L_in│→ │C_in│→ │Buck-Boost │→ │ L_CM     │→ │R_esr│→ │Cout │→ │Rload │
%  └──────┘  └────┘  └────┘  └───────────┘  └──────────┘  └─────┘  └─────┘  └──────┘
%                                  │
%                              [MOSFET]
%                            R_sn ─ C_sn (snubber)
%                                  │
%                             [PWM Generator]
%

% Blok konum matrisi [sol üst sağ alt] - 80px yükseklik, uygun aralıklar
POS = struct();

% Satır 1: Ana güç yolu (Y=60-160)
POS.Vin         = [30,   80,  90,  160];
POS.L_in        = [150,  80, 200,  160];
POS.C_in        = [260,  80, 310,  160];
POS.MOSFET      = [380,  60, 480,  200];   % Switch
POS.L_main      = [540,  80, 590,  160];   % Ana endüktör
POS.Diode       = [650,  80, 700,  160];   % Serbest dönen diyot
POS.L_CM        = [760,  80, 810,  160];   % CM choke
POS.R_esr       = [870,  80, 920,  160];   % ESR direnci
POS.Cout        = [980,  80, 1030, 160];   % Çıkış kapasitörü
POS.Rload       = [1090, 80, 1140, 160];   % Yük

% Satır 2: Snubber (Y=240-320)
POS.R_sn        = [380, 270, 430,  330];
POS.C_sn        = [480, 270, 530,  330];

% Satır 3: Kontrol - PWM (Y=380-440)
POS.PWM_Gen     = [380, 380, 500,  440];

% Satır 4: Scopes (sağ taraf)
POS.Scope_Vout  = [1200,  60, 1260, 120];
POS.Scope_IL    = [1200, 140, 1260, 200];
POS.Scope_Vsw   = [1200, 220, 1260, 280];
POS.Scope_Vin   = [1200, 300, 1260, 360];

% Ground referansları
POS.GND1        = [30,  220,  70,  260];   % Vin GND
POS.GND2        = [1090,220, 1130, 260];   % Yük GND

%% ------ 4. BLOK EKLEME --------------------------------------------------

fprintf('  [1/8] Kaynak ve giriş filtresi ekleniyor...\n');

% ---- 4.1 DC Gerilim Kaynağı (Vin) ----------------------------------------
add_block('fl_lib/Electrical/Electrical Sources/DC Voltage Source', ...
    [mdlName '/Vin'], ...
    'Position', POS.Vin, ...
    'v', 'Vin');

% ---- 4.2 Giriş EMI Filtresi: L_in ----------------------------------------
add_block('fl_lib/Electrical/Electrical Elements/Inductor', ...
    [mdlName '/L_in'], ...
    'Position', POS.L_in, ...
    'l', 'L_in_val');
add_block('foundation.electrical.elements.series_inductor', ...
    [mdlName '/L_in']);

% Simscape Electrical'dan standart inductor bloğu kullan
delete_block([mdlName '/L_in']);
add_block('fl_lib/Electrical/Electrical Elements/Inductor', ...
    [mdlName '/L_in'], ...
    'Position', POS.L_in, ...
    'l', 'L_in_val');

% ---- 4.3 Giriş Filtre Kapasitörü (C_in) -----------------------------------
add_block('fl_lib/Electrical/Electrical Elements/Capacitor', ...
    [mdlName '/C_in'], ...
    'Position', POS.C_in, ...
    'c', 'C_in_val');

fprintf('  [2/8] MOSFET anahtarı ekleniyor...\n');

% ---- 4.4 MOSFET (N-Channel) ----------------------------------------------
add_block('fl_lib/Electrical/Semiconductors & Converters/MOSFET', ...
    [mdlName '/MOSFET'], ...
    'Position', POS.MOSFET, ...
    'Ron', '0.01', ...          % 10 mΩ iletim direnci
    'Vth', '2.5');              % Eşik gerilimi

fprintf('  [3/8] Ana endüktör ve diyot ekleniyor...\n');

% ---- 4.5 Ana Endüktör (L_main) -------------------------------------------
add_block('fl_lib/Electrical/Electrical Elements/Inductor', ...
    [mdlName '/L_main'], ...
    'Position', POS.L_main, ...
    'l', 'L_main_val');

% ---- 4.6 Serbest Dönen Diyot (Catch Diode) --------------------------------
add_block('fl_lib/Electrical/Semiconductors & Converters/Diode', ...
    [mdlName '/D_catch'], ...
    'Position', POS.Diode, ...
    'Vf', '0.7', ...            % Forward voltage (Schottky ~0.3V kullanılabilir)
    'Ron', '0.01');

fprintf('  [4/8] EMI/EMC yapıları ekleniyor...\n');

% ---- 4.7 Common-Mode Boğma Bobini (L_CM) -----------------------------------
add_block('fl_lib/Electrical/Electrical Elements/Inductor', ...
    [mdlName '/L_CM'], ...
    'Position', POS.L_CM, ...
    'l', 'L_cm_val');

% ---- 4.8 Snubber: R_sn ---------------------------------------------------
add_block('fl_lib/Electrical/Electrical Elements/Resistor', ...
    [mdlName '/R_sn'], ...
    'Position', POS.R_sn, ...
    'r', 'R_sn_val');

% ---- 4.9 Snubber: C_sn ---------------------------------------------------
add_block('fl_lib/Electrical/Electrical Elements/Capacitor', ...
    [mdlName '/C_sn'], ...
    'Position', POS.C_sn, ...
    'c', 'C_sn_val');

fprintf('  [5/8] Çıkış filtresi ve yük ekleniyor...\n');

% ---- 4.10 ESR Direnci (R_esr) --------------------------------------------
add_block('fl_lib/Electrical/Electrical Elements/Resistor', ...
    [mdlName '/R_esr'], ...
    'Position', POS.R_esr, ...
    'r', 'R_esr_val');

% ---- 4.11 Çıkış Kapasitörü (C_out) ----------------------------------------
add_block('fl_lib/Electrical/Electrical Elements/Capacitor', ...
    [mdlName '/C_out'], ...
    'Position', POS.Cout, ...
    'c', 'Cout_val');

% ---- 4.12 Yük Direnci (R_load) -------------------------------------------
add_block('fl_lib/Electrical/Electrical Elements/Resistor', ...
    [mdlName '/R_load'], ...
    'Position', POS.Rload, ...
    'r', 'Rload_val');

% ---- 4.13 Toprak Referansları (Electrical Reference = GND) ----------------
add_block('fl_lib/Electrical/Electrical Elements/Electrical Reference', ...
    [mdlName '/GND1'], ...
    'Position', POS.GND1);
add_block('fl_lib/Electrical/Electrical Elements/Electrical Reference', ...
    [mdlName '/GND2'], ...
    'Position', POS.GND2);

fprintf('  [6/8] PWM üreteci ve kontrol ekleniyor...\n');

% ---- 4.14 PWM Üreteci (Pulse Generator) -----------------------------------
add_block('simulink/Sources/Pulse Generator', ...
    [mdlName '/PWM_Gen'], ...
    'Position', POS.PWM_Gen, ...
    'Period',    num2str(Ts), ...            % 10 µs (100 kHz)
    'PulseWidth', num2str(D_nom * 100), ... % Görev döngüsü [%]
    'PhaseDelay', '0', ...
    'Amplitude',  '1');

% Voltage-Controlled Switch için gate sürücüsü bağlantısı
% NOT: fl_lib MOSFET gate'i elektriksel port ile uyumludur.
% PWM sinyalini 0-5V gate sinyaline dönüştür
add_block('fl_lib/Electrical/Electrical Sources/Controlled Voltage Source', ...
    [mdlName '/Gate_Driver'], ...
    'Position', [330, 360, 390, 420]);

add_block('simulink/Signal Routing/Gain', ...
    [mdlName '/PWM_Scale'], ...
    'Position', [270, 395, 310, 425], ...
    'Gain', '5');   % 0-1 → 0-5V gate sinyali

fprintf('  [7/8] Ölçüm blokları ve scope\'lar ekleniyor...\n');

% ---- 4.15 Voltaj Ölçüm Blokları -------------------------------------------
% Vout ölçüm
add_block('fl_lib/Electrical/Electrical Sensors/Voltage Sensor', ...
    [mdlName '/VM_Vout'], ...
    'Position', [1150, 80, 1190, 160]);

% Vsw ölçüm (MOSFET drain-source)
add_block('fl_lib/Electrical/Electrical Sensors/Voltage Sensor', ...
    [mdlName '/VM_Vsw'], ...
    'Position', [380, 230, 420, 310]);

% Vin ölçüm (filtre sonrası)
add_block('fl_lib/Electrical/Electrical Sensors/Voltage Sensor', ...
    [mdlName '/VM_Vin'], ...
    'Position', [260, 230, 300, 310]);

% Akım ölçüm (endüktör akımı)
add_block('fl_lib/Electrical/Electrical Sensors/Current Sensor', ...
    [mdlName '/CM_IL'], ...
    'Position', [540, 230, 580, 310]);

% ---- 4.16 SCOPE BLOKLARI --------------------------------------------------
% Scope_Vout: Çıkış gerilimi (transient + steady-state)
add_block('simulink/Sinks/Scope', ...
    [mdlName '/Scope_Vout'], ...
    'Position', POS.Scope_Vout);
set_param([mdlName '/Scope_Vout'], ...
    'NumInputPorts', '1', ...
    'Title', 'Cikis Gerilimi - Vout (24V)');

% Scope_IL: Endüktör akımı
add_block('simulink/Sinks/Scope', ...
    [mdlName '/Scope_IL'], ...
    'Position', POS.Scope_IL);
set_param([mdlName '/Scope_IL'], ...
    'NumInputPorts', '1', ...
    'Title', 'Enduktor Akimi - I_L');

% Scope_Vsw: MOSFET anahtarlama gerilimi
add_block('simulink/Sinks/Scope', ...
    [mdlName '/Scope_Vsw'], ...
    'Position', POS.Scope_Vsw);
set_param([mdlName '/Scope_Vsw'], ...
    'NumInputPorts', '1', ...
    'Title', 'MOSFET Anahtarlama Gerilimi - Vsw (Snubber etkisi)');

% Scope_Vin: Giriş gerilimi (filtrelenmiş)
add_block('simulink/Sinks/Scope', ...
    [mdlName '/Scope_Vin_filt'], ...
    'Position', POS.Scope_Vin);
set_param([mdlName '/Scope_Vin_filt'], ...
    'NumInputPorts', '1', ...
    'Title', 'Filtrelenmis Giris Gerilimi - Vin_filt');

% Simscape PS-Simulink dönüştürücüleri
add_block('nesl_utility/PS-Simulink Converter', ...
    [mdlName '/PS2SL_Vout'], ...
    'Position', [1145, 95, 1175, 145]);
add_block('nesl_utility/PS-Simulink Converter', ...
    [mdlName '/PS2SL_IL'], ...
    'Position', [1145, 155, 1175, 205]);
add_block('nesl_utility/PS-Simulink Converter', ...
    [mdlName '/PS2SL_Vsw'], ...
    'Position', [1145, 235, 1175, 285]);
add_block('nesl_utility/PS-Simulink Converter', ...
    [mdlName '/PS2SL_Vin'], ...
    'Position', [1145, 315, 1175, 365]);

% Simulink-PS dönüştürücü (gate driver için)
add_block('nesl_utility/Simulink-PS Converter', ...
    [mdlName '/SL2PS_Gate'], ...
    'Position', [290, 365, 320, 395]);

% Simscape Solver
add_block('nesl_utility/Solver Configuration', ...
    [mdlName '/SolverCfg'], ...
    'Position', [30, 290, 130, 340]);

fprintf('  [8/8] Bağlantılar yapılıyor...\n');

%% ------ 5. BAĞLANTILARI YAP -----------------------------------------------
% add_line(mdl, 'SrcBlk/port', 'DstBlk/port', 'autorouting','smart')

% Yardımcı fonksiyon
AL = @(s,d) add_line(mdlName, s, d, 'autorouting', 'smart');

% ---- 5.1 Ana güç yolu bağlantıları ----------------------------------------
% Vin + → L_in
AL('Vin/+', 'L_in/+');
% L_in → C_in (paralel bağlı)
AL('L_in/-', 'C_in/+');
% L_in/-  → MOSFET Drain
AL('L_in/-', 'MOSFET/D');
% Vin - / C_in - / MOSFET Source / D_catch Kathode → GND1
AL('Vin/-',     'GND1/~');
AL('C_in/-',    'GND1/~');

% MOSFET Source → Ana endüktör
AL('MOSFET/S', 'L_main/+');
AL('MOSFET/S', 'D_catch/p');  % Diyot anod = switch node

% D_catch katot → GND (Buck-Boost topolojisinde diyot toprak tarafında)
AL('D_catch/n', 'GND1/~');

% L_main → L_CM
AL('L_main/-', 'L_CM/+');

% L_CM → R_esr → C_out (ve yük)
AL('L_CM/-', 'R_esr/+');
AL('R_esr/-', 'C_out/+');
AL('R_esr/-', 'R_load/+');
AL('C_out/-', 'GND2/~');
AL('R_load/-','GND2/~');

% ---- 5.2 Snubber bağlantıları (MOSFET Drain-Source paralel) ----------------
AL('MOSFET/D', 'R_sn/+');
AL('R_sn/-',   'C_sn/+');
AL('C_sn/-',   'MOSFET/S');

% ---- 5.3 Gate sürücü bağlantıları ------------------------------------------
% PWM → Scale → SL2PS → Gate_Driver → MOSFET Gate
AL('PWM_Gen/1',   'PWM_Scale/1');
AL('PWM_Scale/1', 'SL2PS_Gate/1');
AL('SL2PS_Gate/1','Gate_Driver/+');
AL('Gate_Driver/+','MOSFET/G');
AL('Gate_Driver/-','GND1/~');

% ---- 5.4 Ölçüm bağlantıları ------------------------------------------------
% Vout ölçüm (R_load üzerinde)
AL('R_load/+', 'VM_Vout/+');
AL('VM_Vout/-','GND2/~');

% Vsw ölçüm (MOSFET Drain-Source)
AL('MOSFET/D', 'VM_Vsw/+');
AL('VM_Vsw/-', 'MOSFET/S');

% Vin ölçüm (C_in üzerinde = filtre sonrası)
AL('C_in/+', 'VM_Vin/+');
AL('VM_Vin/-','GND1/~');

% IL ölçüm (endüktör üzerinde seri)
AL('L_main/+', 'CM_IL/+');
AL('CM_IL/-',  'D_catch/p');

% ---- 5.5 PS→Simulink dönüşüm ve Scope bağlantıları -------------------------
% Vout
AL('VM_Vout/V',  'PS2SL_Vout/1');
AL('PS2SL_Vout/1','Scope_Vout/1');

% IL
AL('CM_IL/I',   'PS2SL_IL/1');
AL('PS2SL_IL/1','Scope_IL/1');

% Vsw
AL('VM_Vsw/V',   'PS2SL_Vsw/1');
AL('PS2SL_Vsw/1','Scope_Vsw/1');

% Vin_filt
AL('VM_Vin/V',        'PS2SL_Vin/1');
AL('PS2SL_Vin/1','Scope_Vin_filt/1');

% ---- 5.6 Simscape Solver bağlantısı -----------------------------------------
add_line(mdlName, 'SolverCfg/RConn1', 'GND1/~', 'autorouting','smart');

%% ------ 6. ETIKETLER VE ACIKLAMALAR ----------------------------------------
% Blok isimlerini Türkçe etiketle
set_param([mdlName '/Vin'],        'Name', 'Vin_Kaynak_12-36V');
set_param([mdlName '/L_in'],       'Name', 'L_in_10uH_EMI_Filtre');
set_param([mdlName '/C_in'],       'Name', 'C_in_1uF_EMI_Filtre');
set_param([mdlName '/MOSFET'],     'Name', 'MOSFET_N_100kHz');
set_param([mdlName '/L_main'],     'Name', 'L_main_68uH');
set_param([mdlName '/D_catch'],    'Name', 'D_Schottky_Serbest_Donen');
set_param([mdlName '/L_CM'],       'Name', 'L_CM_5uH_OrtakMod');
set_param([mdlName '/R_esr'],      'Name', 'R_ESR_10mohm');
set_param([mdlName '/C_out'],      'Name', 'C_out_22uF_LowESR');
set_param([mdlName '/R_load'],     'Name', 'R_Yuk_10ohm_57W');
set_param([mdlName '/R_sn'],       'Name', 'R_Snubber_10ohm');
set_param([mdlName '/C_sn'],       'Name', 'C_Snubber_100nF');
set_param([mdlName '/PWM_Gen'],    'Name', 'PWM_100kHz');

%% ------ 7. SCOPE AYARLARI --------------------------------------------------
% Her scope için özel görüntüleme ayarları

% Vout Scope
set_param([mdlName '/Scope_Vout'], ...
    'SaveToWorkspace',     'on', ...
    'SaveName',            'simOut_Vout', ...
    'LimitDataPoints',     'off', ...
    'YMin',               '20', ...
    'YMax',               '28');

% IL Scope
set_param([mdlName '/Scope_IL'], ...
    'SaveToWorkspace',     'on', ...
    'SaveName',            'simOut_IL', ...
    'LimitDataPoints',     'off', ...
    'YMin',               '-1', ...
    'YMax',               '5');

% Vsw Scope
set_param([mdlName '/Scope_Vsw'], ...
    'SaveToWorkspace',     'on', ...
    'SaveName',            'simOut_Vsw', ...
    'LimitDataPoints',     'off');

% Vin Scope
set_param([mdlName '/Scope_Vin_filt'], ...
    'SaveToWorkspace',     'on', ...
    'SaveName',            'simOut_Vin', ...
    'LimitDataPoints',     'off');

%% ------ 8. KAYDET ----------------------------------------------------------
save_system(mdlName, fullfile(pwd, [mdlName '.slx']));
fprintf('\n✓ Model başarıyla oluşturuldu: %s.slx\n', mdlName);
fprintf('  Konum: %s\n\n', pwd);

%% ------ 9. SIMÜLASYON VE SCOPE GÖRÜNTÜSÜ ALMA ----------------------------
fprintf('Simülasyon çalıştırılıyor (%.0f ms)...\n', t_steady*1000);

simOut = sim(mdlName);

fprintf('✓ Simülasyon tamamlandı.\n\n');

%% ------ 10. SONUÇLARI ÇIKAR VE GRAFIK ÇIZDIR ------------------------------
% Workspace'den scope verilerini al
t_vout = simOut_Vout.time;
v_vout = simOut_Vout.signals.values;

t_il   = simOut_IL.time;
i_il   = simOut_IL.signals.values;

t_vsw  = simOut_Vsw.time;
v_vsw  = simOut_Vsw.signals.values;

% ---- FIGURE 1: Tüm kanallar (2x2 alt grafik) ----------------------------
figure('Name', 'Buck-Boost 24V - Tam Dalga Formu', ...
       'NumberTitle', 'off', ...
       'Position', [100 100 1200 700]);

% --- 10.1 Vout (tüm süre = transient + steady) ---------------------------
subplot(2,2,1);
plot(t_vout*1000, v_vout, 'b', 'LineWidth', 1.5);
hold on;
yline(24, 'r--', '24V Hedef', 'LineWidth', 1.2);
xlabel('Zaman [ms]');
ylabel('Vout [V]');
title('Çıkış Gerilimi - Vout');
legend('Vout', 'Hedef (24V)', 'Location','best');
grid on; xlim([0, t_steady*1000]);
ylim([0, 30]);

% --- 10.2 Endüktör Akımı -------------------------------------------------
subplot(2,2,2);
plot(t_il*1000, i_il, 'm', 'LineWidth', 1.5);
xlabel('Zaman [ms]');
ylabel('I_L [A]');
title('Endüktör Akımı - I_L');
grid on; xlim([0, t_steady*1000]);

% --- 10.3 Vsw (MOSFET anahtarlama) - Snubber etkisi ----------------------
subplot(2,2,3);
plot(t_vsw*1000, v_vsw, 'r', 'LineWidth', 1.2);
xlabel('Zaman [ms]');
ylabel('Vsw [V]');
title('MOSFET Anahtarlama Gerilimi - Vsw (Snubber etkisi)');
grid on; xlim([0, t_steady*1000]);

% --- 10.4 Son 0.5 ms - Steady-state ripple yakın görüntü ----------------
subplot(2,2,4);
t_end = t_steady;
t_start_ss = t_end - 0.0005;   % Son 0.5 ms
idx_ss = t_vout >= t_start_ss;
plot(t_vout(idx_ss)*1000, v_vout(idx_ss), 'b', 'LineWidth', 1.5);
hold on;
yline(24, 'r--', '24V', 'LineWidth', 1.2);
xlabel('Zaman [ms]');
ylabel('Vout [V]');
title('Sürekli Hal - Vout Ripple (son 0.5ms)');
grid on;

sgtitle(sprintf('Buck-Boost 24V | Vin=%.0fV | fs=100kHz | L=68µH | Cout=22µF', Vin_val), ...
    'FontSize', 14, 'FontWeight', 'bold');

% Grafik kaydet
fig1_path = fullfile(pwd, 'BuckBoost_FullWaveform.png');
exportgraphics(gcf, fig1_path, 'Resolution', 300);
fprintf('✓ Grafik kaydedildi: %s\n', fig1_path);

% ---- FIGURE 2: Geçici hal yakın görünüm (ilk 2 ms) ----------------------
figure('Name', 'Buck-Boost 24V - Geçici Hal (Transient)', ...
       'NumberTitle', 'off', ...
       'Position', [150 150 1000 500]);

t_tr_end = 0.002;   % İlk 2 ms
idx_tr   = t_vout <= t_tr_end;

subplot(1,2,1);
plot(t_vout(idx_tr)*1000, v_vout(idx_tr), 'b', 'LineWidth', 1.8);
hold on;
yline(24, 'r--', '24V Hedef', 'LineWidth', 1.2);
xlabel('Zaman [ms]'); ylabel('Vout [V]');
title('GEÇİCİ HAL - Vout (İlk 2 ms)');
legend('Vout', 'Hedef'); grid on;

idx_tr_il = t_il <= t_tr_end;
subplot(1,2,2);
plot(t_il(idx_tr_il)*1000, i_il(idx_tr_il), 'm', 'LineWidth', 1.8);
xlabel('Zaman [ms]'); ylabel('I_L [A]');
title('GEÇİCİ HAL - I_L (İlk 2 ms)');
grid on;

sgtitle('Buck-Boost 24V - GEÇİCİ HAL ANALİZİ', 'FontSize', 13, 'FontWeight', 'bold');

fig2_path = fullfile(pwd, 'BuckBoost_Transient.png');
exportgraphics(gcf, fig2_path, 'Resolution', 300);
fprintf('✓ Geçici hal grafiği kaydedildi: %s\n', fig2_path);

%% ------ 11. ÖZET RAPOR ---------------------------------------------------
fprintf('\n');
fprintf('╔══════════════════════════════════════════════════╗\n');
fprintf('║         BUCK-BOOST 24V - TASARIM ÖZETİ          ║\n');
fprintf('╠══════════════════════════════════════════════════╣\n');
fprintf('║  Giriş Gerilimi (Vin)   : %.1f V               ║\n', Vin_val);
fprintf('║  Çıkış Gerilimi (Vout)  : 24 V                  ║\n');
fprintf('║  Anahtarlama Frek. (fs) : 100 kHz               ║\n');
fprintf('║  Nominal Görev Döngüsü  : %.3f (%.1f%%)        ║\n', D_nom, D_nom*100);
fprintf('║  Ana Endüktör (L_main)  : 68 µH                 ║\n');
fprintf('║  Çıkış Kapasitörü (Cout): 22 µF (Low-ESR)       ║\n');
fprintf('╠══════════════════════════════════════════════════╣\n');
fprintf('║  EMI/EMC YAPILARI:                               ║\n');
fprintf('║  - Giriş LC Filtresi    : L=10µH, C=1µF         ║\n');
fprintf('║  - MOSFET Snubber       : R=10Ω, C=100nF        ║\n');
fprintf('║  - CM Boğma Bobini      : L=5µH                 ║\n');
fprintf('║  - Çıkış ESR            : 10 mΩ                 ║\n');
fprintf('╠══════════════════════════════════════════════════╣\n');
fprintf('║  Yük                    : %.1f Ω (%.1f W)      ║\n', Rload, Pout);
fprintf('║  Çıkış Akımı            : 2.4 A                  ║\n');
fprintf('╚══════════════════════════════════════════════════╝\n\n');
fprintf('Giriş gerilimini değiştirmek için:\n');
fprintf('  >> Vin = 12;  sim(''BuckBoost_24V'')  %% 12V giriş\n');
fprintf('  >> Vin = 36;  sim(''BuckBoost_24V'')  %% 36V giriş\n\n');
