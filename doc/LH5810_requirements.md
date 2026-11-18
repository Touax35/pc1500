LH5810/LH5811 — Functional Requirements	
1. CPU Interface and Register Access	
ID	Functional Requirement
REQ-LH5810-0001	The I/O controller SHALL allow the CPU to read and write internal registers through the D0–D7 data bus and the CS and RS register-selection signals.
REQ-LH5810-0002	When CS2=0, CS1=1, and CS0=1, the selected register SHALL be determined by RS3–RS0 according to the controller operation table.
REQ-LH5810-0003	A read access to register U SHALL place the contents of register U on D0–D7 and SHALL clear the RD flag.
REQ-LH5810-0004	The controller SHALL provide access to register U when CS2:CS0=011 and RS3:RS0=0101.
REQ-LH5810-0005	The controller SHALL allow register L to be loaded with the data present on D0–D7 during a selected write access.
REQ-LH5810-0006	During a read access to register U, the contents of register U SHALL be driven onto D0–D7.
REQ-LH5810-0007	During a write access to register F, the data present on D0–D7 SHALL be stored in register F.
REQ-LH5810-0008	During a write access to register OPC, the data present on D0–D7 SHALL be stored in register OPC.
REQ-LH5810-0009	During a read access to register OPC, its contents SHALL be placed on D0–D7.
REQ-LH5810-0010	During a write access to register G, the data present on D0–D7 SHALL be stored in register G.
REQ-LH5810-0011	During a read access to register G, its contents SHALL be placed on D0–D7.
REQ-LH5810-0012	During a write access to register MSK, the MSK0–MSK3 interrupt mask bits SHALL be updated.
REQ-LH5810-0013	During a read access to register MSK, the states of CL1, SD1, PB7, and IRQ SHALL be returned in bits 7–4 of the data bus.
REQ-LH5810-0014	During a write access to register IF, the writable IF0 and IF1 bits SHALL be updated.
REQ-LH5810-0015	The RD and TD bits of register IF SHALL be read-only.
	
2. Port A — PA0–PA7	
ID	Functional Requirement
REQ-LH5810-0101	The I/O controller SHALL provide an 8-bit bidirectional port PA0–PA7.
REQ-LH5810-0102	The I/O controller SHALL allow the direction of each PA bit to be configured independentlythrough the DDA register.
REQ-LH5810-0103	When DDAi=0, PAi SHALL be configured as an input and the corresponding OPA output SHALL be disabled.
REQ-LH5810-0104	When DDAi=1, PAi SHALL be configured as an output and SHALL drive the corresponding OPA bit.
REQ-LH5810-0105	When DDAi=1, writing a value to OPA SHALL update the corresponding PAi output value.
REQ-LH5810-0106	When DDAi=0, the value present on PAi SHALL be capturable into OPA during a port read operation.
REQ-LH5810-0107	Following an internal reset, PA0–PA7 SHALL be configured as inputs.
REQ-LH5810-0108	Following reset, PA0–PA7 SHALL be placed in the high-impedance state.
	
3. Port B — PB0–PB7	
ID	Functional Requirement
REQ-LH5810-0201	The I/O controller SHALL provide an 8-bit bidirectional port PB0–PB7.
REQ-LH5810-0202	The I/O controller SHALL allow the direction of each PB bit to be configured independentlythrough the DDB register.
REQ-LH5810-0203	Register OPB SHALL provide storage for input and output data associated with port PB.
REQ-LH5810-0204	Register DDB SHALL control the direction of each of the eight PB0–PB7 bits independently.
REQ-LH5810-0205	When DDBi=0, the corresponding PBi SHALL be configured as an input.
REQ-LH5810-0206	When DDBi=1, the corresponding PBi SHALL be configured as an output driven by OPB.
REQ-LH5810-0207	When MSK1=1, PB7 is configured as an input, and a rising edge occurs on PB7, the controller SHALL request an interrupt from the CPU.
REQ-LH5810-0208	Following an internal reset, PB0–PB7 SHALL be configured as inputs.
REQ-LH5810-0209	Following reset, PB0–PB7 SHALL be placed in the high-impedance state.
	
4. Port C and PΦ	
ID	Functional Requirement
REQ-LH5810-0301	The I/O controller SHALL provide an 8-bit output port PC0–PC7 controlled by register OPC.
REQ-LH5810-0302	Register OPC SHALL be accessible for CPU read and write operations.
REQ-LH5810-0303	The data present on the data bus SHALL be latched into OPC on the falling edge of the external PΦ input clock.
REQ-LH5810-0304	Following reset, PC0–PC7 SHALL be driven to the low logic level.
	
5. Interrupt Controller	
ID	Functional Requirement
REQ-LH5810-0401	The controller SHALL generate an interrupt request on INT when an enabled interrupt source is detected. The interrupt sources SHALL include IRQ, PB7, RD, and TD.
REQ-LH5810-0402	The controller SHALL set IF0 to 1 on a rising edge of the IRQ input.
REQ-LH5810-0403	The controller SHALL set IF1 to 1 on a rising edge of PB7 when PB7 is configured as an input.
REQ-LH5810-0404	When MSK0=1 and a rising edge occurs on IRQ, the controller SHALL generate an interrupt request to the CPU.
REQ-LH5810-0405	When MSK1=1, PB7 is configured as an input, and a rising edge occurs on PB7, the controller SHALL generate an interrupt request to the CPU.
REQ-LH5810-0406	When MSK2=1 and RD is asserted, the controller SHALL generate an interrupt request to the CPU.
REQ-LH5810-0407	When MSK3=1 and TD is asserted, the controller SHALL generate an interrupt request to the CPU.
REQ-LH5810-0408	When the corresponding interrupt mask bit is 0, the associated interrupt source SHALL NOT generate an interrupt request on INT.
REQ-LH5810-0409	The controller SHALL allow IF0 and IF1 to be cleared by a CPU write to the IF register.
	
6. Clock Source and Clock Divider	
ID	Functional Requirement
REQ-LH5810-0501	The controller SHALL allow the serial clock source to be selected between the internal ΦOS clock and the external CL0 clock using G3.
REQ-LH5810-0502	The controller SHALL support the eight clock division ratios Φ/1, Φ/2, Φ/128, Φ/256, Φ/512, Φ/1024, Φ/2048, and Φ/4096.
REQ-LH5810-0503	When G3=0, the clock used by the controller SHALL be derived from ΦOS.
REQ-LH5810-0504	When G3=1, the clock used by the controller SHALL be derived from CL0.
REQ-LH5810-0505	When G2:G0=000, the clock divider SHALL select Φ/1.
REQ-LH5810-0506	When G2:G0=001, the clock divider SHALL select Φ/2.
REQ-LH5810-0507	When G2:G0=010, the clock divider SHALL select Φ/128.
REQ-LH5810-0508	When G2:G0=011, the clock divider SHALL select Φ/256.
REQ-LH5810-0509	When G2:G0=100, the clock divider SHALL select Φ/512.
REQ-LH5810-0510	When G2:G0=101, the clock divider SHALL select Φ/1024.
REQ-LH5810-0511	When G2:G0=110, the clock divider SHALL select Φ/2048.
REQ-LH5810-0512	When G2:G0=111, the clock divider SHALL select Φ/4096.
REQ-LH5810-0513	When G4=0, the clock output SHALL be disabled.
REQ-LH5810-0514	When G4=1 and G3=0, the clock output SHALL be enabled using the internal clock source.
	
7. WAIT Controller and Slow Memory Interface	
ID	Functional Requirement
REQ-LH5810-0601	When W0·ME0 + W1·ME1 = 1, the controller SHALL assert WAIT to temporarily suspend CPU operation.
REQ-LH5810-0602	The controller SHALL provide eight programmable wait-state configurations using G7–G5 of register G.
REQ-LH5810-0603	When G7:G5=000, the controller SHALL provide tP=2.5t and tA=11.5t.
REQ-LH5810-0604	When G7:G5=001, the controller SHALL provide tP=2.5t and tA=6.5t.
REQ-LH5810-0605	When G7:G5=010, the controller SHALL provide tP=2.5t and tA=3.5t.
REQ-LH5810-0606	When G7:G5=011, the controller SHALL provide tP=2.5t and tA=2.5t.
REQ-LH5810-0607	When G7:G5=100, the controller SHALL provide tP=1.5t and tA=12.5t.
REQ-LH5810-0608	When G7:G5=101, the controller SHALL provide tP=1.5t and tA=7.5t.
REQ-LH5810-0609	When G7:G5=110, the controller SHALL provide tP=1.5t and tA=4.5t.
REQ-LH5810-0610	When G7:G5=111, the controller SHALL provide tP=1.5t and tA=3.5t.
REQ-LH5810-0611	When W0·ME0 + W1·ME1 = 0, DME0 and DME1 SHALL respectively follow ME0 and ME1.
REQ-LH5810-0612	When a WAIT condition is active on W0/ME0, DME0 SHALL be generated with the programmed precharge time.
REQ-LH5810-0613	When a WAIT condition is active on W1/ME1, DME1 SHALL be generated with the programmed precharge time.
REQ-LH5810-0614	During an access to the I/O controller itself, WAIT SHALL be asserted for one CPU machine cycle.
	
8. Serial Data Reception	
ID	Functional Requirement
REQ-LH5810-0701	The serial receiver SHALL detect the start of reception when SD1 transitions from the idle state 1 to 0 and SHALL sample received data on rising edges of CL1.
REQ-LH5810-0702	The serial receiver SHALL set the RD flag to 1 when reception of an 8-bit data word is completed.
REQ-LH5810-0703	The controller SHALL use CL1 as the serial receive clock.
REQ-LH5810-0704	SD1 SHALL be sampled on the rising edge of CL1.
REQ-LH5810-0705	The controller SHALL leave the serial receiver idle state when SD1 transitions from 1 to 0.
REQ-LH5810-0706	After detecting the start bit, the controller SHALL receive the following eight data bits.
REQ-LH5810-0707	After receiving eight data bits, the received data SHALL be stored in internal register U.
REQ-LH5810-0708	Upon completion of the eight-bit reception, the RD flag SHALL be set to 1.
REQ-LH5810-0709	Upon completion of the eight-bit reception, one stop bit set to 1 shall be received.
REQ-LH5810-0710	Reading the received data by the CPU SHALL clear the RD flag.

9. Serial Data Transmission	
ID	Functional Requirement
REQ-LH5810-0801	The serial transmitter SHALL transmit data using a format consisting of one start bit, eight data bits, and two stop bits.
REQ-LH5810-0802	The transmitter SHALL generate a start bit before transmitting the eight data bits.
REQ-LH5810-0803	The transmitter SHALL generate two stop bits after transmitting the eight data bits.
REQ-LH5810-0804	Upon completion of a serial transmission, the TD flag SHALL be set to 1.
REQ-LH5810-0805	The TD flag SHALL be cleared when the CPU loads new transmit data into register L.
REQ-LH5810-0806	The serial clock divider SHALL support the Φ/128 transmission clock ratio.
REQ-LH5810-0807	The serial clock divider SHALL support the Φ/256 transmission clock ratio.
REQ-LH5810-0808	The serial clock divider SHALL support the Φ/512 transmission clock ratio.
REQ-LH5810-0809	The serial clock divider SHALL support the Φ/1024 transmission clock ratio.
REQ-LH5810-0810	The serial clock divider SHALL support the Φ/2048 transmission clock ratio.
REQ-LH5810-0811	The serial clock divider SHALL support the Φ/4096 transmission clock ratio.
	
10. Serial Modulation / Cassette Interface	
ID	Functional Requirement
REQ-LH5810-0901	When F6=0, SD0 SHALL operate in normal serial data transfer mode.
REQ-LH5810-0902	When F6=1, SD0 SHALL operate in modulated serial data transfer mode.
REQ-LH5810-0903	F0–F2 SHALL select the division ratio of the FX modulation clock.
REQ-LH5810-0904	F3–F5 SHALL select the division ratio of the FY modulation clock.
REQ-LH5810-0905	The controller SHALL support FX and FY clock rates of Φ/64, Φ/128, Φ/256, Φ/512, and Φ/1024.
REQ-LH5810-0906	In modulated mode, SD0 SHALL be generated from the serial transmit signal SX0 and the FX/FY modulation clocks according to the specified modulation function.
	
11. Reset and Initial States	
ID	Functional Requirement
REQ-LH5810-1001	**OBSOLETE (2026-11-18, owner decision).** Former text: "When RESET is held at 1 for at least three ΦOS clock cycles, the controller SHALL perform an internal reset, clear the internal registers, and configure PA and PB as inputs with the exception of the clock divider." The three-cycle minimum is a condition on the RESET input (lh5810.pdf p.77), not a behaviour to implement; the implementation resets asynchronously. The reset effects remain required by REQ-LH5810-1002 to 1004 and 1012. A shorter pulse stays undefined (REQ-LH5810-1013).
REQ-LH5810-1002	Following an internal reset, all applicable internal registers SHALL be cleared to 0 with the exception of the clock divider.
REQ-LH5810-1003	Following an internal reset, PA0–PA7 SHALL be configured as inputs.
REQ-LH5810-1004	Following an internal reset, PB0–PB7 SHALL be configured as inputs.
REQ-LH5810-1005	Following reset, D0–D7 SHALL be placed in the high-impedance state.
REQ-LH5810-1006	Following reset, PA0–PA7 SHALL be placed in the high-impedance state.
REQ-LH5810-1007	Following reset, PB0–PB7 SHALL be placed in the high-impedance state.
REQ-LH5810-1008	Following reset, PC0–PC7 SHALL be driven to the low logic level.
REQ-LH5810-1009	Following reset, INT SHALL be driven to the low logic level.
REQ-LH5810-1010	Following reset, SD0 SHALL be driven to the high logic level.
REQ-LH5810-1011	Following reset, CL0 SHALL be driven to the low logic level.
REQ-LH5810-1012	The internal clock divider SHALL retain its state during reset as specified.
REQ-LH5810-1013	When RESET is held at 1 for at less than three ΦOS clock cycles, behavior is not defined.

12. Data Bus and External Interface	
ID	Functional Requirement
REQ-LH5810-1101	The controller SHALL provide a bidirectional 8-bit CPU data interface D0–D7.
REQ-LH5810-1102	During a CPU read operation, the selected register data SHALL be driven onto D0–D7.
	
13. Functional Register Map	
ID	Functional Requirement
REQ-LH5810-1201	The F register SHALL be writable by the CPU.
REQ-LH5810-1202	The OPC register SHALL be writable by the CPU.
REQ-LH5810-1203	The OPC register SHALL be readable by the CPU.
REQ-LH5810-1204	The G register SHALL be writable by the CPU.
REQ-LH5810-1205	The G register SHALL be readable by the CPU.
REQ-LH5810-1206	The MSK register SHALL be writable by the CPU.
REQ-LH5810-1208	IF0 and IF1 SHALL be writable through the IF register.
REQ-LH5810-1210	OPA SHALL provide the input and output data buffer for PA
REQ-LH5810-1211	OPB SHALL provide the input/output data buffer for PB.
REQ-LH5810-1212	DDB SHALL control the direction of PB.
REQ-LH5810-1213	OPC SHALL be readable and writable.
	
14. I/O Controller Operation Decode	
ID	Functional Requirement
REQ-LH5810-1301	The controller SHALL decode the CS2, CS1, CS0, RS3, RS2, RS1, RS0, and R/W signals to determine the requested operation.
REQ-LH5810-1302	The controller SHALL perform the U-register read operation and clear RD during the same operation.
REQ-LH5810-1303	The controller SHALL store D0–D7 into F for the corresponding write operation.
REQ-LH5810-1304	The controller SHALL store D0–D7 into OPC for the corresponding write operation.
REQ-LH5810-1305	The controller SHALL return OPC on D0–D7 for the corresponding read operation.
REQ-LH5810-1306	The controller SHALL store D0–D7 into G for the corresponding write operation.
REQ-LH5810-1307	The controller SHALL return G on D0–D7 for the corresponding read operation.
REQ-LH5810-1308	The controller SHALL store D0–D7 into MSK for the corresponding write operation.
REQ-LH5810-1309	The controller SHALL return the specified MSK status information on D0–D7 for the corresponding read operation.
REQ-LH5810-1310	The controller SHALL store the writable IF bits during the corresponding IF write operation.
REQ-LH5810-1311	The controller SHALL return IF status information during the corresponding IF read operation.
REQ-LH5810-1312	The controller SHALL latch the data bus into OPC on the falling edge of PΦ when the corresponding latch operation is selected.
REQ-LH5810-1313 The controller SHALL reset the internal clock divider when CS2:CS0=011, RS3:RS0=0100, and R/W=0.
REQ-LH5810-1314	The controller SHALL store D0-D7 into DDA for the corresponding write operation.
REQ-LH5810-1315	The controller SHALL return DDA on D0-D7 for the corresponding read operation.
REQ-LH5810-1316	The controller SHALL store D0-D7 into DDB for the corresponding write operation.
REQ-LH5810-1317	The controller SHALL return DDB on D0-D7 for the corresponding read operation.
REQ-LH5810-1318 The controller SHALL store D0-D7 into OPA for the corresponding write operation.
REQ-LH5810-1319 The controller SHALL return the contents of PAi on D0-D7 for the corresponding read operation.
REQ-LH5810-1320 The controller SHALL store D0-D7 into OPB for the corresponding write operation.
REQ-LH5810-1321 The controller SHALL return the contents of PBi on D0-D7 for the corresponding read operation.
