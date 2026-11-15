

entity PC1500 is
end entity PC1500;

architecture PC1500_arch of PC1500 is

    component LH5801 is
        port (
            RESETn : in    std_logic;
            XL     : inout std_logic_vector(1 downto 0);
            pOS    : out   std_logic;
            wWAIT  : in    std_logic;
            HA     : out   std_logic;
            AD     : out   std_logic_vector(7 downto 0);
            ME0    : out   std_logic;
            ME1    : out   std_logic;
            D      : inout std_logic_vector(7 downto 0);
            INN    : inout std_logic_vector(7 downto 0);
            RWn    : out   std_logic;
            NMI    : in    std_logic;
            MI     : in    std_logic;
            HINn   : in    std_logic;
            H      : out   std_logic_vector(7 downto 0);
            VA     : in    std_logic;
            VB     : in    std_logic;
            VM     : in    std_logic;
            VDIS   : in    std_logic;
            PU     : out   std_logic;
            PV     : out   std_logic;
            DISP   : out   std_logic;
            OPF    : out   std_logic;
            BAK    : out   std_logic;
            BRQ    : in    std_logic;
            OD     : out   std_logic;
            Pphi   : out   std_logic;
            BFO    : out   std_logic;
            BFI    : in    std_logic
        );
        end component LH5801;

        component TC5514 is
            port (
                A   : in std_logic_vector(9 downto 0);
                IO  : inout std_logic_vector(3 downto 0);
                CSn : in std_logic;
                RW  : in std_logic
            );
        end component TC5514;

        component HM6116 is
            port (
                A   : in std_logic_vector(10 downto 0);
                IO  : inout std_logic_vector(7 downto 0);
                CSn : in std_logic;
                OEn : in std_logic;
                WEn : in std_logic
            );
        end component HM6116;

        component TC40H138 is
            Port (
                A    : in  STD_LOGIC_VECTOR (2 downto 0);
                G1   : in  STD_LOGIC;
                nG2A : in  STD_LOGIC;
                nG2B : in  STD_LOGIC;
                Y    : out STD_LOGIC_VECTOR (7 downto 0)
            );
        end component TC40H138;

        component TC40H139 is
            Port (
                nG1 : in  STD_LOGIC;
                A1  : in  STD_LOGIC;
                B1  : in  STD_LOGIC;
                Y1  : out STD_LOGIC_VECTOR (3 downto 0);
                nG2 : in  STD_LOGIC;
                A2  : in  STD_LOGIC;
                B2  : in  STD_LOGIC;
                Y2  : out STD_LOGIC_VECTOR (3 downto 0)
            );
        end component TC40H139;

        -- ROM at 0xC000
        component SC618128F is
            port (
                nOE0 : in std_logic;                     
                nOE1 : in std_logic;                     
                A    : in std_logic_vector(13 downto 0); 
                D    : out std_logic_vector(7 downto 0)  
            );
        end component SC618128F;

        -- LCD driver
        component SC882G is
            port (
                S : out std_logic_vector(40 downto 1);
                VA : in std_logic;
                VB : in std_logic;
                DIS : in std_logic;
                HA : in std_logic;
                DIO : inout std_logic_vector(4 downto 1);
                RW : in std_logic;
                CE : in std_logic;
                B : in std_logic_vector(8 downto 1)
            );
        end component SC882G;


begin
end architecture PC1500_arch;
