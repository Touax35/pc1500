# LH5810/LH5811 Formal Test Specification Suite

**Document Version:** 2.0  
**Framework Alignment:** OSVVM (TLM Scoreboard, CovModel FSM/Expr, TestRunner Sequences)  
**Target RTL:** LH5810/LH5811 I/O Port Controller  

---

## 1. CPU Interface & Register Access

### TC-LH5810-100: CPU Register Bus Access via D0–D7/CS/RS
- **Reference:** REQ-LH5810-0001
- **Objective:** Validate CPU-initiated read/write operations to internal registers through the data bus and register-select signals.
- **Stimulus/Procedure:** Generate valid CS2:CS0=011 combinations with RS3:RS0 decoding; drive R/W=0 (write) and R/W=1 (read); transfer 8-bit patterns on D0–D7.
- **Expected Result:** Selected register updates or reflects correct data per R/W phase; bus arbitration remains stable.
- **Verification Mechanism:** Scoreboard compares D0–D7 against reference model; assertion checks CS/RS decode validity.

### TC-LH5810-101:CS0 & RS3–RS0
- **Reference:** REQ-LH5810-0002
- **Objective:** Confirm register targeting follows the controller operation table.
- **Stimulus/Procedure:** Sweep all defined RS3:RS0 codes with CS2:CS1:CS0=011; perform the corresponding read/write operation.
- **Expected Result:** Only the addressed operation is selected; no cross-register update or bus leakage occurs.
- **Verification Mechanism:** CovModel FSM/CovExpr covers all defined decode combinations; scoreboard checks selected register.

### TC-LH5810-102: U Register Read → D0–D7 & RD Clear
- **Reference:** REQ-LH5810-0003, REQ-LH5810-0006, REQ-LH5810-1302
- **Objective:** Verify U data is driven onto D0–D7 and RD is cleared by the same read operation.
- **Stimulus/Procedure:** Establish a known U value through a serial reception; issue CS=011, RS=0101, R/W=1.
- **Expected Result:** U value appears on D0–D7; RD transitions to 0 as part of the U-read operation.
- **Verification Mechanism:** Scoreboard compares U and bus data; assertion checks same-operation RD clearing.

### TC-LH5810-103: Access to Register U at CS=011, RS=0101
- **Reference:** REQ-LH5810-0004
- **Objective:** Confirm U is selected by the specified address.
- **Stimulus/Procedure:** Issue U read cycles with CS2:CS0=011 and RS3:RS0=0101.
- **Expected Result:** U is selected exclusively.
- **Verification Mechanism:** Decode coverage and scoreboard.

### TC-LH5810-104: L Register Write
- **Reference:** REQ-LH5810-0005
- **Objective:** Verify CPU data is loaded into L during the transmit-data write operation.
- **Stimulus/Procedure:** Drive CS=011, RS=0110, R/W=0 with patterns 00, FF, AA, 55 and random values.
- **Expected Result:** L receives the written byte.
- **Verification Mechanism:** Scoreboard/reference model checks L; assertion checks write-enable alignment.

### TC-LH5810-105: L Load Clears TD
- **Reference:** REQ-LH5810-0005, REQ-LH5810-0805
- **Objective:** Verify loading new transmit data clears TD.
- **Stimulus/Procedure:** First establish TD=1 after a completed transmission; write a new byte to L.
- **Expected Result:** TD becomes 0 when new transmit data is loaded.
- **Verification Mechanism:** Assertion monitors TD transition; scoreboard checks IF state.

### TC-LH5810-106: F Register Write
- **Reference:** REQ-LH5810-0007, REQ-LH5810-1201, REQ-LH5810-1303
- **Objective:** Validate CPU writes to F.
- **Stimulus/Procedure:** Write all relevant F patterns, including F6 and independent FX/FY fields.
- **Expected Result:** F stores the supplied data.
- **Verification Mechanism:** Scoreboard and write-enable assertion.

### TC-LH5810-107: OPC Read/Write & PΦ Latch
- **Reference:** REQ-LH5810-0008, REQ-LH5810-0009, REQ-LH5810-0302, REQ-LH5810-1202, REQ-LH5810-1203, REQ-LH5810-1213, REQ-LH5810-1304, REQ-LH5810-1305, REQ-LH5810-1312
- **Objective:** Verify CPU access to OPC and external PΦ falling-edge latch.
- **Stimulus/Procedure:** Write/read OPC; separately drive D0–D7 and apply PΦ falling edges with selected latch operation.
- **Expected Result:** CPU writes/readbacks are correct; PΦ falling edge captures the bus value.
- **Verification Mechanism:** Scoreboard plus PΦ edge assertion.

### TC-LH5810-108: G Register Read/Write
- **Reference:** REQ-LH5810-0010, REQ-LH5810-0011, REQ-LH5810-1204, REQ-LH5810-1205, REQ-LH5810-1306, REQ-LH5810-1307
- **Objective:** Confirm G register write/read behavior.
- **Stimulus/Procedure:** Write representative and exhaustive G patterns; read back.
- **Expected Result:** Readback matches stored value.
- **Verification Mechanism:** Scoreboard cross-check.

### TC-LH5810-109: MSK Write & Status Readback
- **Reference:** REQ-LH5810-0012, REQ-LH5810-0013, REQ-LH5810-1206, REQ-LH5810-1308, REQ-LH5810-1309
- **Objective:** Verify interrupt masks and high-nibble input status readback.
- **Stimulus/Procedure:** Write MSK0–MSK3; vary CL1, SD1, PB7 and IRQ; read MSK.
- **Expected Result:** Bits 3–0 reflect masks; bits 7–4 reflect CL1, SD1, PB7 and IRQ respectively.
- **Verification Mechanism:** CovExpr covers mask/status combinations; scoreboard checks bit mapping.

### TC-LH5810-110: IF Writable and Read-Only Bits
- **Reference:** REQ-LH5810-0014, REQ-LH5810-0015, REQ-LH5810-1208, REQ-LH5810-1310, REQ-LH5810-1311
- **Objective:** Verify IF0/IF1 are writable while RD/TD remain read-only.
- **Stimulus/Procedure:** Attempt writes to all IF bits while independently generating RD and TD hardware activity; read IF.
- **Expected Result:** IF0/IF1 follow CPU writes; RD/TD ignore CPU writes and reflect hardware state.
- **Verification Mechanism:** Scoreboard and R/O assertions.

### TC-LH5810-111: DDA Register Write/Read
- **Reference:** REQ-LH5810-1314, REQ-LH5810-1315
- **Objective:** Verify DDA CPU access.
- **Stimulus/Procedure:** Write all-zeros, all-ones, AA, 55 and random values; read DDA.
- **Expected Result:** Readback equals written DDA.
- **Verification Mechanism:** Scoreboard and decode assertion.

### TC-LH5810-112: DDB Register Write/Read
- **Reference:** REQ-LH5810-1316, REQ-LH5810-1317, REQ-LH5810-1212
- **Objective:** Verify DDB CPU access and direction programming.
- **Stimulus/Procedure:** Write/read DDB patterns; monitor PB direction.
- **Expected Result:** Readback is correct and each DDBi controls PBi direction.
- **Verification Mechanism:** Scoreboard + CovState direction matrix.

### TC-LH5810-113: OPA Register Write
- **Reference:** REQ-LH5810-1318, REQ-LH5810-1210
- **Objective:** Verify CPU writes to OPA.
- **Stimulus/Procedure:** Configure selected PA bits as outputs; write OPA patterns.
- **Expected Result:** OPA stores data and output PA bits reflect OPA where DDAi=1.
- **Verification Mechanism:** Scoreboard + pin-state assertion.

### TC-LH5810-114: PA Readback on CPU Read
- **Reference:** REQ-LH5810-1319
- **Objective:** Verify a CPU read of PA returns the current PA input values.
- **Stimulus/Procedure:** Configure PA bits as inputs; drive external PA patterns; issue PA read.
- **Expected Result:** D0–D7 contain current PA values.
- **Verification Mechanism:** Scoreboard compares pin sample with bus value.

### TC-LH5810-115: OPB Register Write
- **Reference:** REQ-LH5810-1320, REQ-LH5810-1211
- **Objective:** Verify CPU writes to OPB.
- **Stimulus/Procedure:** Configure PB bits as outputs; write OPB patterns.
- **Expected Result:** OPB stores data and driven PB bits reflect OPB.
- **Verification Mechanism:** Scoreboard + pin-state assertion.

### TC-LH5810-116: PB Readback on CPU Read
- **Reference:** REQ-LH5810-1321
- **Objective:** Verify a CPU read of PB returns current PB input values.
- **Stimulus/Procedure:** Configure PB bits as inputs; drive external PB patterns; issue PB read.
- **Expected Result:** D0–D7 contain current PB values.
- **Verification Mechanism:** Scoreboard compares pin sample with bus value.

### TC-LH5810-117: Internal Divider Reset Command
- **Reference:** REQ-LH5810-1313
- **Objective:** Verify the dedicated CPU operation resets the internal divider.
- **Stimulus/Procedure:** Set G = 12H (Φ/128, CL0 enabled). Select CS2:CS0=011, RS3:RS0=0100, R/W=0 from three divider phases with CL0 low and three with CL0 high.
- **Expected Result:** CL0 is low after the operation. The first CL0 rising edge comes at the same time after it in all six cases, within 64 ΦOS cycles.
- **Verification Mechanism:** Check of the CL0 level, and comparison of the measured times.
- **Note:** `lh5810.pdf` does not give the CL0 level after the operation. The RTL treats CL0 as the last stage of the divider, because the cassette read of the CE-150 ROM works only when CL0 goes low (`devices/ce150/doc/LH5810_RS4_reset_report.md`).

---

## 2. Port A — PA0–PA7

### TC-LH5810-200: Bidirectional Port & Independent Direction Control
- **Reference:** REQ-LH5810-0101, REQ-LH5810-0102
- **Objective:** Verify 8-bit bidirectional capability and per-bit DDA control.
- **Stimulus/Procedure:** Sweep DDA values including 00, FF, AA, 55 and one-hot patterns.
- **Expected Result:** Each PA bit independently follows input/output configuration.
- **Verification Mechanism:** CovState direction matrix; pin assertions.

### TC-LH5810-201: Input/Output Configuration
- **Reference:** REQ-LH5810-0103, REQ-LH5810-0104
- **Objective:** Confirm input disables the corresponding output and output drives OPA.
- **Stimulus/Procedure:** Toggle each DDAi while applying external pin values and OPA data.
- **Expected Result:** DDAi=0 → input/high-Z driver; DDAi=1 → PAi driven from OPAi.
- **Verification Mechanism:** Impedance assertion and scoreboard.

### TC-LH5810-202: OPA Write Updates PA
- **Reference:** REQ-LH5810-0105
- **Objective:** Verify output data propagation.
- **Stimulus/Procedure:** Set DDA=FF; write OPA with multiple patterns.
- **Expected Result:** PA equals OPA.
- **Verification Mechanism:** Pin scoreboard.

### TC-LH5810-203: PA Input Capture
- **Reference:** REQ-LH5810-0106
- **Objective:** Verify PA input values are captured into OPA during port read.
- **Stimulus/Procedure:** Set DDA=00; drive external PA; issue PA read.
- **Expected Result:** OPA captures PA and bus returns the PA value.
- **Verification Mechanism:** Scoreboard checks PA→OPA→D0–D7 path.

### TC-LH5810-204: Reset Defaults
- **Reference:** REQ-LH5810-0107, REQ-LH5810-0108
- **Objective:** Verify PA reset state.
- **Stimulus/Procedure:** Program PA as outputs, then hold RESET high for at least three ΦOS cycles.
- **Expected Result:** PA becomes input and high impedance.
- **Verification Mechanism:** DDA readback and Z-state assertion.

### TC-LH5810-205: Input↔Output Transition
### PA-DIR-001
- **Objective:** Verify clean direction changes on individual bits.
- **Stimulus/Procedure:** Alternate DDAi 0→1→0 while changing OPA and external PA.
- **Expected Result:** No unintended driven value or persistent contention.
- **Verification Mechanism:** Pin monitor + assertion.

---

## 3. Port B — PB0–PB7

### TC-LH5810-300: Bidirectional Port & DDB Control
- **Reference:** REQ-LH5810-0201, REQ-LH5810-0202, REQ-LH5810-0203, REQ-LH5810-0204
- **Objective:** Verify PB and DDB functionality.
- **Stimulus/Procedure:** Sweep DDB patterns and OPB data.
- **Expected Result:** Each PB bit independently follows DDB configuration.
- **Verification Mechanism:** CovState + scoreboard.

### TC-LH5810-301: PB Input/Output Mode
- **Reference:** REQ-LH5810-0205, REQ-LH5810-0206
- **Objective:** Confirm DDBi=0 is input and DDBi=1 is output driven by OPB.
- **Stimulus/Procedure:** Toggle each DDBi and monitor PB/OPB.
- **Expected Result:** Correct direction and no unintended drive.
- **Verification Mechanism:** Pin assertions.

### TC-LH5810-302: PB7 Rising Edge Interrupt
- **Reference:** REQ-LH5810-0207
- **Objective:** Verify PB7 interrupt source.
- **Stimulus/Procedure:** Configure PB7 input, set MSK1=1, apply 0→1 transition.
- **Expected Result:** IF1 is set and INT is requested.
- **Verification Mechanism:** Edge assertion + scoreboard.

### TC-LH5810-303: PB7 Output Mode Suppresses PB7 Interrupt
### PB7-INT-002
- **Objective:** Verify PB7 interrupt is only usable in input mode.
- **Stimulus/Procedure:** Configure PB7 output and toggle its driven value.
- **Expected Result:** No PB7 input interrupt is generated.
- **Verification Mechanism:** INT/IF1 assertion.

### TC-LH5810-304: Reset Defaults
- **Reference:** REQ-LH5810-0208, REQ-LH5810-0209
- **Objective:** Verify PB reset state.
- **Stimulus/Procedure:** Program PB outputs then reset.
- **Expected Result:** PB0–PB7 become inputs and high impedance.
- **Verification Mechanism:** DDB readback + Z-state assertion.

---

## 4. Port C & PΦ

### TC-LH5810-400: PC Output & OPC Access
- **Reference:** REQ-LH5810-0301, REQ-LH5810-0302
- **Objective:** Verify PC0–PC7 are controlled by OPC and CPU-accessible.
- **Stimulus/Procedure:** Write/read OPC with multiple patterns.
- **Expected Result:** PC equals OPC and readback matches.
- **Verification Mechanism:** Scoreboard.

### TC-LH5810-401: PΦ Falling-Edge Latch
- **Reference:** REQ-LH5810-0303, REQ-LH5810-1312
- **Objective:** Confirm D0–D7 are latched into OPC on PΦ falling edge.
- **Stimulus/Procedure:** Change bus data around PΦ; issue selected latch operation; monitor edge.
- **Expected Result:** Value present at the specified latch event is stored.
- **Verification Mechanism:** Edge assertion + scoreboard.

### TC-LH5810-402: Reset → PC Low
- **Reference:** REQ-LH5810-0304, REQ-LH5810-1008
- **Objective:** Verify PC reset value.
- **Stimulus/Procedure:** Hold RESET for at least three ΦOS cycles.
- **Expected Result:** PC0–PC7 are driven low.
- **Verification Mechanism:** Pin scoreboard.

---

## 5. Interrupt Controller

### TC-LH5810-500: IRQ Interrupt Source
- **Reference:** REQ-LH5810-0401, REQ-LH5810-0402, REQ-LH5810-0404
- **Objective:** Verify IRQ generates INT when MSK0=1, and that IF0 is set on the IRQ rising edge.
- **Stimulus/Procedure:** Set MSK0=1; apply IRQ rising edge.
- **Expected Result:** IF0=1 and INT asserted.
- **Verification Mechanism:** Edge/latency assertion + scoreboard.

### TC-LH5810-501: PB7 Interrupt Source
- **Reference:** REQ-LH5810-0403, REQ-LH5810-0405
- **Objective:** Verify PB7 rising edge generates INT when enabled and configured as input.
- **Stimulus/Procedure:** Configure PB7 input, MSK1=1, apply rising edge.
- **Expected Result:** IF1=1 and INT asserted.
- **Verification Mechanism:** CovExpr + assertion.

### TC-LH5810-502: RD Interrupt Source
- **Reference:** REQ-LH5810-0406
- **Objective:** Verify RD generates INT when MSK2=1.
- **Stimulus/Procedure:** Set MSK2=1; complete a serial reception.
- **Expected Result:** RD=1 and INT asserted.
- **Verification Mechanism:** RX scoreboard + INT assertion.

### TC-LH5810-503: TD Interrupt Source
- **Reference:** REQ-LH5810-0407
- **Objective:** Verify TD generates INT when MSK3=1.
- **Stimulus/Procedure:** Set MSK3=1; transmit a complete frame.
- **Expected Result:** TD=1 and INT asserted at transmission completion.
- **Verification Mechanism:** TX scoreboard + INT assertion.

### TC-LH5810-504: Mask=0 Suppresses Each Interrupt Source
- **Reference:** REQ-LH5810-0408
- **Objective:** Verify each interrupt source is independently suppressible.
- **Stimulus/Procedure:** For each source set its MSK bit to 0 and trigger the source.
- **Expected Result:** Associated INT request remains inactive.
- **Verification Mechanism:** Four-source × mask cross coverage.

### TC-LH5810-505: IF0/IF1 CPU Clear
- **Reference:** REQ-LH5810-0409
- **Objective:** Verify IF0 and IF1 can be cleared by CPU write.
- **Stimulus/Procedure:** Generate IF0/IF1, write zeros to corresponding IF bits.
- **Expected Result:** IF0/IF1 clear; RD/TD remain hardware-controlled.
- **Verification Mechanism:** Scoreboard + assertion.

### TC-LH5810-506: Multiple Interrupt Sources
### INT-CROSS-001
- **Objective:** Verify behavior with multiple enabled sources active simultaneously.
- **Stimulus/Procedure:** Enable multiple MSK bits and create overlapping IRQ/PB7/RD/TD events.
- **Expected Result:** INT remains asserted while at least one enabled source is active.
- **Verification Mechanism:** CovExpr cross coverage and reference model.

---

## 6. Clock Source & Divider

### TC-LH5810-600: Clock Source Selection
- **Reference:** REQ-LH5810-0501, REQ-LH5810-0503, REQ-LH5810-0504
- **Objective:** Verify G3 selects ΦOS or CL0.
- **Stimulus/Procedure:** Configure G3=0 and G3=1 while providing distinguishable source clocks.
- **Expected Result:** Controller clock follows the selected source.
- **Verification Mechanism:** Frequency/edge scoreboard.

### TC-LH5810-601: Φ/1
- **Reference:** REQ-LH5810-0502, REQ-LH5810-0505
- **Objective:** Verify G2:G0=000, and together with REQ-LH5810-0506–0512, confirm that all eight programmable clock division ratios (Φ/1, Φ/2, Φ/128, Φ/256, Φ/512, Φ/1024, Φ/2048, Φ/4096) are supported.
- **Stimulus/Procedure:** Select 000 and count output/controller clock edges.
- **Expected Result:** Φ/1 behavior.
- **Verification Mechanism:** Period/frequency assertion.

### TC-LH5810-602: Φ/2
- **Reference:** REQ-LH5810-0506
- **Objective:** Verify G2:G0=001.
- **Stimulus/Procedure:** Select 001 and measure division.
- **Expected Result:** Φ/2.
- **Verification Mechanism:** Period/frequency assertion.

### TC-LH5810-603: Φ/128
- **Reference:** REQ-LH5810-0507
- **Objective:** Verify G2:G0=010.
- **Stimulus/Procedure:** Select 010 and measure division.
- **Expected Result:** Φ/128.
- **Verification Mechanism:** Divider scoreboard.

### TC-LH5810-604: Φ/256
- **Reference:** REQ-LH5810-0508
- **Objective:** Verify G2:G0=011.
- **Stimulus/Procedure:** Select 011 and measure division.
- **Expected Result:** Φ/256.
- **Verification Mechanism:** Divider scoreboard.

### TC-LH5810-605: Φ/512
- **Reference:** REQ-LH5810-0509
- **Objective:** Verify G2:G0=100.
- **Stimulus/Procedure:** Select 100 and measure division.
- **Expected Result:** Φ/512.
- **Verification Mechanism:** Divider scoreboard.

### TC-LH5810-606: Φ/1024
- **Reference:** REQ-LH5810-0510
- **Objective:** Verify G2:G0=101.
- **Stimulus/Procedure:** Select 101 and measure division.
- **Expected Result:** Φ/1024.
- **Verification Mechanism:** Divider scoreboard.

### TC-LH5810-607: Φ/2048
- **Reference:** REQ-LH5810-0511
- **Objective:** Verify G2:G0=110.
- **Stimulus/Procedure:** Select 110 and measure division.
- **Expected Result:** Φ/2048.
- **Verification Mechanism:** Divider scoreboard.

### TC-LH5810-608: Φ/4096
- **Reference:** REQ-LH5810-0512
- **Objective:** Verify G2:G0=111.
- **Stimulus/Procedure:** Select 111 and measure division.
- **Expected Result:** Φ/4096.
- **Verification Mechanism:** Divider scoreboard.

### TC-LH5810-609: Clock Output Enable
- **Reference:** REQ-LH5810-0513, REQ-LH5810-0514
- **Objective:** Verify G4 enable behavior.
- **Stimulus/Procedure:** Exercise G4/G3 combinations.
- **Expected Result:** G4=0 disables clock output; G4=1 with G3=0 enables internal-clock output.
- **Verification Mechanism:** Output-clock assertion.

### TC-LH5810-610: Divider Reset Operation
- **Reference:** REQ-LH5810-1313
- **Objective:** Verify the dedicated divider reset operation.
- **Stimulus/Procedure:** Run divider, issue CS=011/RS=0100/R/W=0.
- **Expected Result:** Divider internal state is reset.
- **Verification Mechanism:** Divider reference model.

---

## 7. WAIT Controller & Slow Memory Interface

### TC-LH5810-700: WAIT Assertion Logic
- **Reference:** REQ-LH5810-0601
- **Objective:** Verify `W0·ME0 + W1·ME1`.
- **Stimulus/Procedure:** Exhaustively exercise W0,W1,ME0,ME1.
- **Expected Result:** WAIT is asserted exactly when the expression is 1.
- **Verification Mechanism:** CovExpr + assertion.

### TC-LH5810-701: Wait State 000
- **Reference:** REQ-LH5810-0602, REQ-LH5810-0603
- **Objective:** Verify tP=2.5t and tA=11.5t.
- **Stimulus/Procedure:** Set G7:G5=000 and activate a wait condition.
- **Expected Result:** Measured timing equals the specified values.
- **Verification Mechanism:** Cycle/time scoreboard.

### TC-LH5810-702: Wait State 001
- **Reference:** REQ-LH5810-0604
- **Objective:** Verify tP=2.5t and tA=6.5t.
- **Stimulus/Procedure:** Set G7:G5=001.
- **Expected Result:** Specified timing.
- **Verification Mechanism:** Timing assertion.

### TC-LH5810-703: Wait State 010
- **Reference:** REQ-LH5810-0605
- **Objective:** Verify tP=2.5t and tA=3.5t.
- **Stimulus/Procedure:** Set G7:G5=010.
- **Expected Result:** Specified timing.
- **Verification Mechanism:** Timing assertion.

### TC-LH5810-704: Wait State 011
- **Reference:** REQ-LH5810-0606
- **Objective:** Verify tP=2.5t and tA=2.5t.
- **Stimulus/Procedure:** Set G7:G5=011.
- **Expected Result:** Specified timing.
- **Verification Mechanism:** Timing assertion.

### TC-LH5810-705: Wait State 100
- **Reference:** REQ-LH5810-0607
- **Objective:** Verify tP=1.5t and tA=12.5t.
- **Stimulus/Procedure:** Set G7:G5=100.
- **Expected Result:** Specified timing.
- **Verification Mechanism:** Timing assertion.

### TC-LH5810-706: Wait State 101
- **Reference:** REQ-LH5810-0608
- **Objective:** Verify tP=1.5t and tA=7.5t.
- **Stimulus/Procedure:** Set G7:G5=101.
- **Expected Result:** Specified timing.
- **Verification Mechanism:** Timing assertion.

### TC-LH5810-707: Wait State 110
- **Reference:** REQ-LH5810-0609
- **Objective:** Verify tP=1.5t and tA=4.5t.
- **Stimulus/Procedure:** Set G7:G5=110.
- **Expected Result:** Specified timing.
- **Verification Mechanism:** Timing assertion.

### TC-LH5810-708: Wait State 111
- **Reference:** REQ-LH5810-0610
- **Objective:** Verify tP=1.5t and tA=3.5t.
- **Stimulus/Procedure:** Set G7:G5=111.
- **Expected Result:** Specified timing.
- **Verification Mechanism:** Timing assertion.

### TC-LH5810-709: DME Follows ME Without Wait
- **Reference:** REQ-LH5810-0611
- **Objective:** Verify DME0=ME0 and DME1=ME1 when no wait condition exists.
- **Stimulus/Procedure:** Exercise all ME combinations with W0=W1=0.
- **Expected Result:** DME outputs follow the corresponding ME inputs.
- **Verification Mechanism:** Cycle-by-cycle assertion.

### TC-LH5810-710: DME0 Precharge Under Wait
- **Reference:** REQ-LH5810-0612
- **Objective:** Verify programmed precharge for ME0.
- **Stimulus/Procedure:** Assert W0 and ME0 with W1/ME1 inactive; exercise all G7:G5 values.
- **Expected Result:** DME0 is generated with the programmed tP/tA behavior.
- **Verification Mechanism:** Timing scoreboard.

### TC-LH5810-711: DME1 Precharge Under Wait
- **Reference:** REQ-LH5810-0613
- **Objective:** Verify programmed precharge for ME1.
- **Stimulus/Procedure:** Assert W1 and ME1 with W0/ME0 inactive; exercise all G7:G5 values.
- **Expected Result:** DME1 follows specified timing.
- **Verification Mechanism:** Timing scoreboard.

### TC-LH5810-712: Self-Access Wait
- **Reference:** REQ-LH5810-0614
- **Objective:** Verify one CPU machine-cycle WAIT during controller access.
- **Stimulus/Procedure:** Perform a CPU register access with W0=W1=0.
- **Expected Result:** WAIT is asserted for exactly one machine cycle.
- **Verification Mechanism:** Cycle-count assertion.

### TC-LH5810-713: Self-Access While External Wait Is Active
### WAIT-SELF-002
- **Objective:** Verify the specified one-cycle termination when W0/W1 are active during controller access.
- **Stimulus/Procedure:** Activate an external wait condition and issue an I/O controller access.
- **Expected Result:** Controller access wait terminates in one cycle as specified.
- **Verification Mechanism:** Timing scoreboard + assertion.

---

## 8. Serial Data Reception

### TC-LH5810-800: Start Detection
- **Reference:** REQ-LH5810-0701, REQ-LH5810-0705
- **Objective:** Verify idle receiver enters receive mode when SD1 transitions 1→0.
- **Stimulus/Procedure:** Hold SD1=1, apply 1→0 transition, then provide CL1.
- **Expected Result:** Receiver leaves idle state and begins data reception.
- **Verification Mechanism:** RX FSM CovModel + assertion.

### TC-LH5810-801: CL1 Rising-Edge Sampling
- **Reference:** REQ-LH5810-0703, REQ-LH5810-0704
- **Objective:** Verify SD1 is sampled on rising CL1 edges.
- **Stimulus/Procedure:** Change SD1 around rising and falling CL1 edges with controlled timing.
- **Expected Result:** Sampling occurs on rising CL1 edges.
- **Verification Mechanism:** Edge assertion + sampled-bit scoreboard.

### TC-LH5810-802: Eight Data Bits
- **Reference:** REQ-LH5810-0706
- **Objective:** Verify exactly eight data bits are received after the start bit.
- **Stimulus/Procedure:** Send known 8-bit patterns including 00, FF, AA, 55 and random data.
- **Expected Result:** All eight bits are captured in the defined order.
- **Verification Mechanism:** RX scoreboard + FSM coverage.

### TC-LH5810-803: U Register Storage
- **Reference:** REQ-LH5810-0707
- **Objective:** Verify the received byte is stored in U.
- **Stimulus/Procedure:** Complete an 8-bit reception.
- **Expected Result:** U equals the received byte.
- **Verification Mechanism:** Scoreboard compares serial reference model with U.

### TC-LH5810-804: RD Set After Eight Data Bits
- **Reference:** REQ-LH5810-0702, REQ-LH5810-0708
- **Objective:** Verify RD becomes 1 at reception completion.
- **Stimulus/Procedure:** Complete eight data-bit samples.
- **Expected Result:** RD=1 after completion.
- **Verification Mechanism:** Cycle/edge assertion.

### TC-LH5810-805: Stop Bit
- **Reference:** REQ-LH5810-0709
- **Objective:** Verify one stop bit at logic 1 is received after the eight data bits.
- **Stimulus/Procedure:** Provide the specified stop bit following the eight data bits.
- **Expected Result:** Receiver processes the complete frame including the stop bit.
- **Verification Mechanism:** RX frame scoreboard.

### TC-LH5810-806: CPU Read Clears RD
- **Reference:** REQ-LH5810-0710
- **Objective:** Verify reading received data clears RD.
- **Stimulus/Procedure:** Complete reception, confirm RD=1, then read U using the CPU.
- **Expected Result:** RD clears after the CPU reads received data.
- **Verification Mechanism:** Assertion + scoreboard.

### TC-LH5810-807: RD Cleared During Reception
### RX-RD-001
- **Objective:** Verify the documented RD lifecycle during a new reception.
- **Stimulus/Procedure:** Establish RD=1, initiate a new frame and sample the eight data bits.
- **Expected Result:** RD is reset during serial data reception and becomes 1 again at completion.
- **Verification Mechanism:** RX lifecycle assertion.

---

## 9. Serial Data Transmission

### TC-LH5810-900: Start Bit and Frame Start
- **Reference:** REQ-LH5810-0801, REQ-LH5810-0802
- **Objective:** Verify a start bit precedes the eight data bits.
- **Stimulus/Procedure:** Load L with a known byte and observe SD0/SX0/CL0.
- **Expected Result:** Start bit is transmitted before all eight data bits.
- **Verification Mechanism:** Serial frame scoreboard.

### TC-LH5810-901: Eight Data Bits
- **Reference:** REQ-LH5810-0801
- **Objective:** Verify all eight transmit data bits are generated in the defined sequence.
- **Stimulus/Procedure:** Transmit 00, FF, AA, 55 and random bytes.
- **Expected Result:** Serial output matches the loaded byte.
- **Verification Mechanism:** Bit-level scoreboard.

### TC-LH5810-902: Two Stop Bits
- **Reference:** REQ-LH5810-0803
- **Objective:** Verify exactly two stop bits follow the data.
- **Stimulus/Procedure:** Observe the complete serial frame.
- **Expected Result:** Two logic-1 stop bits are generated after the eight data bits.
- **Verification Mechanism:** Frame decoder scoreboard.

### TC-LH5810-903: TD Set at Transmission Completion
- **Reference:** REQ-LH5810-0804
- **Objective:** Verify TD becomes 1 when transmission completes.
- **Stimulus/Procedure:** Load L and wait until both stop bits have completed.
- **Expected Result:** TD=1 at completion.
- **Verification Mechanism:** TX FSM assertion + IF scoreboard.

### TC-LH5810-904: TD Cleared by L Load
- **Reference:** REQ-LH5810-0805
- **Objective:** Verify loading new transmit data clears TD.
- **Stimulus/Procedure:** Establish TD=1, then write L.
- **Expected Result:** TD=0 after the L write.
- **Verification Mechanism:** Assertion.

### TC-LH5810-905: Transmission Clock Φ/128
- **Reference:** REQ-LH5810-0806
- **Objective:** Verify transmit clock division Φ/128.
- **Stimulus/Procedure:** Configure G divider for Φ/128 and transmit a frame.
- **Expected Result:** Data-bit timing follows Φ/128.
- **Verification Mechanism:** Clock period scoreboard.

### TC-LH5810-906: Transmission Clock Φ/256
- **Reference:** REQ-LH5810-0807
- **Objective:** Verify Φ/256 transmission clock.
- **Stimulus/Procedure:** Configure Φ/256 and transmit.
- **Expected Result:** Bit timing follows Φ/256.
- **Verification Mechanism:** Timing scoreboard.

### TC-LH5810-907: Transmission Clock Φ/512
- **Reference:** REQ-LH5810-0808
- **Objective:** Verify Φ/512 transmission clock.
- **Stimulus/Procedure:** Configure Φ/512 and transmit.
- **Expected Result:** Bit timing follows Φ/512.
- **Verification Mechanism:** Timing scoreboard.

### TC-LH5810-908: Transmission Clock Φ/1024
- **Reference:** REQ-LH5810-0809
- **Objective:** Verify Φ/1024 transmission clock.
- **Stimulus/Procedure:** Configure Φ/1024 and transmit.
- **Expected Result:** Bit timing follows Φ/1024.
- **Verification Mechanism:** Timing scoreboard.

### TC-LH5810-909: Transmission Clock Φ/2048
- **Reference:** REQ-LH5810-0810
- **Objective:** Verify Φ/2048 transmission clock.
- **Stimulus/Procedure:** Configure Φ/2048 and transmit.
- **Expected Result:** Bit timing follows Φ/2048.
- **Verification Mechanism:** Timing scoreboard.

### TC-LH5810-910: Transmission Clock Φ/4096
- **Reference:** REQ-LH5810-0811
- **Objective:** Verify Φ/4096 transmission clock.
- **Stimulus/Procedure:** Configure Φ/4096 and transmit.
- **Expected Result:** Bit timing follows Φ/4096.
- **Verification Mechanism:** Timing scoreboard.

### TC-LH5810-911: Complete Frame Integrity
### TX-EDGE-001
- **Objective:** Verify start/data/stop framing across representative data patterns.
- **Stimulus/Procedure:** Transmit 00, FF, AA, 55 and random bytes.
- **Expected Result:** Every frame contains one start bit, eight data bits and two stop bits.
- **Verification Mechanism:** Independent serial frame decoder.

---

## 10. Serial Modulation / Cassette Interface

### TC-LH5810-1000: Normal Serial Mode
- **Reference:** REQ-LH5810-0901
- **Objective:** Verify F6=0 selects normal serial output behavior.
- **Stimulus/Procedure:** Set F6=0 and transmit data while varying FX/FY.
- **Expected Result:** SD0 operates in normal serial transfer mode.
- **Verification Mechanism:** Compare SD0 with normal serial transmit reference.

### TC-LH5810-1001: Modulated Serial Mode
- **Reference:** REQ-LH5810-0902
- **Objective:** Verify F6=1 selects modulation.
- **Stimulus/Procedure:** Set F6=1 and transmit a known frame.
- **Expected Result:** SD0 is generated by the modulation function.
- **Verification Mechanism:** Modulation reference model.

### TC-LH5810-1002: FX Divider Selection
- **Reference:** REQ-LH5810-0903
- **Objective:** Verify F0–F2 select FX division.
- **Stimulus/Procedure:** Exercise F0:F2 codes 000–100.
- **Expected Result:** FX rates are Φ/64, Φ/128, Φ/256, Φ/512 and Φ/1024 respectively.
- **Verification Mechanism:** Frequency scoreboard + coverage.

### TC-LH5810-1003: FY Divider Selection
- **Reference:** REQ-LH5810-0904
- **Objective:** Verify F3–F5 select FY division.
- **Stimulus/Procedure:** Exercise F3:F5 codes 000–100.
- **Expected Result:** FY rates are Φ/64, Φ/128, Φ/256, Φ/512 and Φ/1024 respectively.
- **Verification Mechanism:** Frequency scoreboard + coverage.

### TC-LH5810-1004: FX/FY Rate Coverage
- **Reference:** REQ-LH5810-0905
- **Objective:** Verify all supported FX and FY rates.
- **Stimulus/Procedure:** Exhaustively combine the five supported FX values with the five supported FY values.
- **Expected Result:** Every supported pair produces the expected clock rates.
- **Verification Mechanism:** 5×5 CovModel cross coverage.

### TC-LH5810-1005: SD0 Modulation Equation
- **Reference:** REQ-LH5810-0906
- **Objective:** Verify `SD0 = SX0 · FX + SX0̅ · FY`.
- **Stimulus/Procedure:** Exercise SX0=0 and SX0=1 with FX≠FY and FX=FY.
- **Expected Result:** SX0=1 selects FX; SX0=0 selects FY.
- **Verification Mechanism:** Cycle-accurate modulation reference model and assertion.

---

## 11. Reset and Initial States

### TC-LH5810-1100: Internal Reset After ≥3 ΦOS Cycles
- **Reference:** REQ-LH5810-1002, REQ-LH5810-1003, REQ-LH5810-1004 (formerly REQ-LH5810-1001, obsolete since 2026-11-18)
- **Objective:** Verify internal reset activation.
- **Stimulus/Procedure:** Hold RESET=1 for exactly 3, 4 and more ΦOS cycles.
- **Expected Result:** Internal reset occurs and applicable registers/ports reach specified reset state.
- **Verification Mechanism:** Reset assertion and scoreboard.

### TC-LH5810-1101: Internal Registers Cleared
- **Reference:** REQ-LH5810-1002
- **Objective:** Verify applicable internal registers clear to 0.
- **Stimulus/Procedure:** Preload registers with non-zero patterns; assert reset ≥3 ΦOS cycles; inspect reset state.
- **Expected Result:** Applicable registers are 0, except the clock divider.
- **Verification Mechanism:** Register reference model.

### TC-LH5810-1102: PA Reset State
- **Reference:** REQ-LH5810-1003, REQ-LH5810-0107
- **Objective:** Verify PA direction after reset.
- **Stimulus/Procedure:** Preconfigure outputs then reset.
- **Expected Result:** All PA bits are inputs.
- **Verification Mechanism:** DDA scoreboard.

### TC-LH5810-1103: PB Reset State
- **Reference:** REQ-LH5810-1004, REQ-LH5810-0208
- **Objective:** Verify PB direction after reset.
- **Stimulus/Procedure:** Preconfigure outputs then reset.
- **Expected Result:** All PB bits are inputs.
- **Verification Mechanism:** DDB scoreboard.

### TC-LH5810-1104: D0–D7 High-Z After Reset
- **Reference:** REQ-LH5810-1005
- **Objective:** Verify CPU data bus is high impedance.
- **Stimulus/Procedure:** Assert reset and release while no read cycle is active.
- **Expected Result:** D0–D7 are high impedance.
- **Verification Mechanism:** Bus impedance assertion.

### TC-LH5810-1105: PA High-Z After Reset
- **Reference:** REQ-LH5810-1006
- **Objective:** Verify PA drivers are disabled.
- **Stimulus/Procedure:** Assert reset and inspect PA pins.
- **Expected Result:** PA0–PA7 are high impedance.
- **Verification Mechanism:** Pin Z-state assertion.

### TC-LH5810-1106: PB High-Z After Reset
- **Reference:** REQ-LH5810-1007
- **Objective:** Verify PB drivers are disabled.
- **Stimulus/Procedure:** Assert reset and inspect PB pins.
- **Expected Result:** PB0–PB7 are high impedance.
- **Verification Mechanism:** Pin Z-state assertion.

### TC-LH5810-1107: PC Low After Reset
- **Reference:** REQ-LH5810-1008, REQ-LH5810-0304
- **Objective:** Verify PC outputs are low.
- **Stimulus/Procedure:** Assert reset ≥3 ΦOS cycles.
- **Expected Result:** PC0–PC7=0.
- **Verification Mechanism:** Pin scoreboard.

### TC-LH5810-1108: INT Low After Reset
- **Reference:** REQ-LH5810-1009
- **Objective:** Verify INT reset level.
- **Stimulus/Procedure:** Assert reset with interrupt sources inactive.
- **Expected Result:** INT=0.
- **Verification Mechanism:** Assertion.

### TC-LH5810-1109: SD0 High After Reset
- **Reference:** REQ-LH5810-1010
- **Objective:** Verify SD0 reset level.
- **Stimulus/Procedure:** Assert reset.
- **Expected Result:** SD0=1.
- **Verification Mechanism:** Pin assertion.

### TC-LH5810-1110: CL0 Low After Reset
- **Reference:** REQ-LH5810-1011
- **Objective:** Verify CL0 reset level.
- **Stimulus/Procedure:** Assert reset.
- **Expected Result:** CL0=0.
- **Verification Mechanism:** Pin assertion.

### TC-LH5810-1111: Divider Retains State During Reset
- **Reference:** REQ-LH5810-1012
- **Objective:** Verify reset does not clear the internal divider.
- **Stimulus/Procedure:** Start divider at a known non-zero state; assert RESET for ≥3 ΦOS cycles; resume operation.
- **Expected Result:** Divider resumes with retained state as specified.
- **Verification Mechanism:** Divider reference model before/after reset.

### TC-LH5810-1112: RESET <3 ΦOS Cycles
- **Reference:** REQ-LH5810-1013
- **Objective:** Characterize the explicitly undefined reset duration.
- **Stimulus/Procedure:** Apply RESET for 1 and 2 ΦOS cycles.
- **Expected Result:** No functional pass/fail requirement is asserted because behavior is undefined.
- **Verification Mechanism:** Test is informational/robustness-only; no normative assertion.

---

## 12. Data Bus & External Interface

### TC-LH5810-1200: Bidirectional 8-bit Data Bus
- **Reference:** REQ-LH5810-1101
- **Objective:** Verify D0–D7 support CPU write and read directions.
- **Stimulus/Procedure:** Perform write and read cycles for all accessible registers.
- **Expected Result:** Write data is accepted and read data is driven correctly.
- **Verification Mechanism:** Bus monitor + scoreboard.

### TC-LH5810-1201: Selected Register Drives D0–D7
- **Reference:** REQ-LH5810-1102
- **Objective:** Verify only the selected register drives the CPU bus during reads.
- **Stimulus/Procedure:** Read each defined register operation.
- **Expected Result:** D0–D7 contain the selected data.
- **Verification Mechanism:** Bus scoreboard.

### TC-LH5810-1202: D0–D7 High-Z Outside Read
### BUS-001
- **Objective:** Verify bus release when the controller is not driving data.
- **Stimulus/Procedure:** Observe D0–D7 before, during and after CPU reads/writes.
- **Expected Result:** Controller releases D0–D7 outside its read-drive interval.
- **Verification Mechanism:** Z-state assertion.

### TC-LH5810-1203: Data Bus Pattern Coverage
### BUS-002
- **Objective:** Detect stuck-at and bit-order errors.
- **Stimulus/Procedure:** Use 00, FF, AA, 55, walking-1, walking-0 and random patterns on all writable registers.
- **Expected Result:** All eight data bits transfer without corruption.
- **Verification Mechanism:** TLM scoreboard + functional coverage.

---

## 13. Functional Register Map

### TC-LH5810-1300: F Writable
- **Reference:** REQ-LH5810-1201
- **Objective:** Verify F is CPU-writable.
- **Stimulus/Procedure:** Write representative and exhaustive relevant F fields.
- **Expected Result:** F stores CPU data.
- **Verification Mechanism:** Scoreboard.

### TC-LH5810-1301: OPC Readable/Writable
- **Reference:** REQ-LH5810-1202, REQ-LH5810-1203, REQ-LH5810-1213
- **Objective:** Verify OPC CPU access.
- **Stimulus/Procedure:** Write and read OPC.
- **Expected Result:** Readback equals written value.
- **Verification Mechanism:** Scoreboard.

### TC-LH5810-1302: G Readable/Writable
- **Reference:** REQ-LH5810-1204, REQ-LH5810-1205
- **Objective:** Verify G CPU access.
- **Stimulus/Procedure:** Write and read G.
- **Expected Result:** Readback equals stored value.
- **Verification Mechanism:** Scoreboard.

### TC-LH5810-1303: MSK Writable
- **Reference:** REQ-LH5810-1206
- **Objective:** Verify MSK mask bits are writable.
- **Stimulus/Procedure:** Write all 16 MSK combinations.
- **Expected Result:** MSK3:0 equal the written mask.
- **Verification Mechanism:** Coverage + scoreboard.

### TC-LH5810-1304: IF0/IF1 Writable
- **Reference:** REQ-LH5810-1208
- **Objective:** Verify CPU writes to IF0/IF1.
- **Stimulus/Procedure:** Write combinations of IF1:IF0.
- **Expected Result:** Writable bits follow CPU writes.
- **Verification Mechanism:** Scoreboard.

### TC-LH5810-1305: OPA as PA Buffer
- **Reference:** REQ-LH5810-1210
- **Objective:** Verify OPA provides PA input/output buffering.
- **Stimulus/Procedure:** Exercise PA output and input modes.
- **Expected Result:** OPA correctly mediates PA data.
- **Verification Mechanism:** Port scoreboard.

### TC-LH5810-1306: OPB as PB Buffer
- **Reference:** REQ-LH5810-1211
- **Objective:** Verify OPB provides PB input/output buffering.
- **Stimulus/Procedure:** Exercise PB output and input modes.
- **Expected Result:** OPB correctly mediates PB data.
- **Verification Mechanism:** Port scoreboard.

### TC-LH5810-1307: DDB Controls PB Direction
- **Reference:** REQ-LH5810-1212
- **Objective:** Verify DDB controls all eight PB directions.
- **Stimulus/Procedure:** Exercise each DDB bit independently.
- **Expected Result:** Corresponding PB direction changes only.
- **Verification Mechanism:** CovState.

---

## 14. I/O Controller Operation Decode

### TC-LH5810-1400: Complete Operation Decode
- **Reference:** REQ-LH5810-1301
- **Objective:** Verify decoding of CS2:CS0, RS3:RS0 and R/W.
- **Stimulus/Procedure:** Exercise every defined operation-table entry.
- **Expected Result:** Each entry invokes exactly the specified operation.
- **Verification Mechanism:** Exhaustive CovModel decode coverage + scoreboard.

### TC-LH5810-1401: U Read and RD Clear Same Operation
- **Reference:** REQ-LH5810-1302
- **Objective:** Verify U read and RD clear are simultaneous functional consequences of one operation.
- **Stimulus/Procedure:** Set RD=1 and issue U read.
- **Expected Result:** U is driven and RD clears.
- **Verification Mechanism:** Same-cycle assertion.

### TC-LH5810-1402: Register Write Decode
- **Reference:** REQ-LH5810-1303, REQ-LH5810-1304, REQ-LH5810-1306, REQ-LH5810-1308, REQ-LH5810-1310, REQ-LH5810-1314, REQ-LH5810-1316, REQ-LH5810-1318, REQ-LH5810-1320
- **Objective:** Verify each write decode routes D0–D7 to the intended register.
- **Stimulus/Procedure:** Write unique patterns to F, OPC, G, MSK, IF, DDA, DDB, OPA and OPB.
- **Expected Result:** Only intended destination changes.
- **Verification Mechanism:** Register-delta scoreboard.

### TC-LH5810-1403: Register/Port Read Decode
- **Reference:** REQ-LH5810-1305, REQ-LH5810-1307, REQ-LH5810-1309, REQ-LH5810-1311, REQ-LH5810-1315, REQ-LH5810-1317, REQ-LH5810-1319, REQ-LH5810-1321
- **Objective:** Verify each read decode returns the specified source.
- **Stimulus/Procedure:** Read OPC, G, MSK, IF, DDA, DDB, PA and PB.
- **Expected Result:** D0–D7 contain the specified source value.
- **Verification Mechanism:** Read-data scoreboard.

### TC-LH5810-1404: PΦ Latch Decode
- **Reference:** REQ-LH5810-1312
- **Objective:** Verify PΦ latch operation occurs only for its selected decode.
- **Stimulus/Procedure:** Apply PΦ falling edges with and without the latch operation selected.
- **Expected Result:** OPC changes only when the specified latch operation is selected.
- **Verification Mechanism:** Edge assertion + scoreboard.

### TC-LH5810-1405: Divider Reset Decode
- **Reference:** REQ-LH5810-1313
- **Objective:** Verify divider reset is invoked by exactly the specified operation.
- **Stimulus/Procedure:** Apply the defined reset-divider decode and neighboring non-reset decodes.
- **Expected Result:** Only the defined operation resets the divider.
- **Verification Mechanism:** Decode coverage + divider scoreboard.

---

## 15. Cross-Functional OSVVM Coverage

### TC-LH5810-1500: Register Decode Coverage
### COV-001
- **Objective:** Achieve coverage of all defined operation-table entries.
- **Stimulus/Procedure:** Run directed and randomized CPU access sequences.
- **Expected Result:** All defined CS/RS/R/W operation bins are hit.
- **Verification Mechanism:** OSVVM CovModel FSM/coverage bins.

### TC-LH5810-1501: Port Direction Coverage
### COV-002
- **Objective:** Cover all DDA/DDB direction combinations.
- **Stimulus/Procedure:** Use 00, FF, AA, 55, walking patterns and random masks.
- **Expected Result:** All per-bit direction states and representative combinations are covered.
- **Verification Mechanism:** CovState.

### TC-LH5810-1502: Interrupt Source × Mask Coverage
### COV-003
- **Objective:** Cover each interrupt source enabled and disabled.
- **Stimulus/Procedure:** Cross IRQ/PB7/RD/TD with corresponding MSK bit.
- **Expected Result:** All source/mask combinations are observed.
- **Verification Mechanism:** CovExpr.

### TC-LH5810-1503: Serial RX Data Pattern Coverage
### COV-004
- **Objective:** Cover representative and random receive bytes.
- **Stimulus/Procedure:** Receive 00, FF, AA, 55, walking patterns and random data.
- **Expected Result:** All patterns are correctly stored in U.
- **Verification Mechanism:** RX scoreboard + coverage.

### TC-LH5810-1504: Serial TX Data Pattern Coverage
### COV-005
- **Objective:** Cover representative and random transmit bytes.
- **Stimulus/Procedure:** Transmit 00, FF, AA, 55, walking patterns and random data.
- **Expected Result:** Complete frames are correct.
- **Verification Mechanism:** TX frame scoreboard.

### TC-LH5810-1505: Clock Divider Coverage
### COV-006
- **Objective:** Cover all eight G2:G0 divider codes and both source selections.
- **Stimulus/Procedure:** Cross G3 with all G2:G0 values.
- **Expected Result:** All 16 combinations are covered.
- **Verification Mechanism:** CovModel cross.

### TC-LH5810-1506: Wait-State Coverage
### COV-007
- **Objective:** Cover all eight G7:G5 timing configurations with both ME channels.
- **Stimulus/Procedure:** Exercise W0/ME0 and W1/ME1 independently for all timing codes.
- **Expected Result:** All timing bins are covered.
- **Verification Mechanism:** Timing coverage model.

### TC-LH5810-1507: Modulation FX × FY Coverage
### COV-008
- **Objective:** Cover all supported FX/FY rate pairs.
- **Stimulus/Procedure:** Exercise the five supported FX rates against the five supported FY rates.
- **Expected Result:** 25 supported combinations are covered.
- **Verification Mechanism:** CovModel cross.

### TC-LH5810-1508: Reset State Coverage
### COV-009
- **Objective:** Verify all specified reset output states.
- **Stimulus/Procedure:** Reset from multiple programmed configurations.
- **Expected Result:** D bus, PA, PB, PC, INT, SD0 and CL0 reach their specified states; divider state is retained.
- **Verification Mechanism:** Reset scoreboard + assertions.

---

## 16. Traceability Summary

The suite shall provide verification coverage for all requirements:

- **0001–0015:** CPU interface and register access
- **0101–0108:** Port A
- **0201–0209:** Port B
- **0301–0304:** Port C/PΦ
- **0401–0409:** Interrupt controller
- **0501–0514:** Clock source/divider
- **0601–0614:** WAIT controller
- **0701–0710:** Serial reception
- **0801–0811:** Serial transmission
- **0901–0906:** Serial modulation/cassette
- **1001–1013:** Reset and initial states
- **1101–1102:** Data bus
- **1201–1213:** Functional register map
- **1301–1321:** I/O operation decode

**Important:** `REQ-LH5810-1013` specifies undefined behavior for RESET held for less than three ΦOS cycles; it is therefore retained as an informational/robustness test and not as a normative pass/fail requirement.
