--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

with AdaBee.MAC.MLME.SAP.Requests;
with AdaBee.PHY;
with AdaBee.Time_Units;

--  This package implements the logic for performing passive, active, and
--  enhanced active scans.
--
--  The scan is started by calling `Begin_Scan` and passing the
--  MLME-SCAN.request primitive. The PHY is then configured to begin scanning
--  the first supported channel in the PHY.
--
--  Once the PHY emits the Operation_Complete event at the end of the scan,
--  the `Notify_Operation_Complete` procedure must be called. This reads the
--  received packet from the PHY, then either saves the beacon data in the
--  MLME-SCAN.confirm primitive or emits a MLME-BEACON-NOTIFY.indication
--  primitive depending on the current value of the macAutoRequest PIB
--  attribute, then configures the PHY to start scanning the next channel.
--
--  The MLME-SCAN.confirm primitive is sent once all channels have been
--  scanned.

private package AdaBee.MAC.MLME.Beacon_Scan
  with Elaborate_Body, SPARK_Mode
is
   use all type AdaBee.PHY.State_Kind;
   use type AdaBee.PHY.RF_Channel_Number;

   function Is_Valid_SCAN_Req (Request : SAP.MLME_Request_Type) return Boolean
   with Global => null;
   --  Returns True if `Request` contains an MLME-SCAN.request primitive with
   --  the ScanType set to one of the supported scan types.

   function Is_Valid_SCAN_Req
     (Handle : AdaBee.MAC.MLME.SAP.Requests.Service_Handle) return Boolean
   with Global => null;
   --  Returns True if the `Handle` contains an MLME-SCAN.request
   --  primitive with the ScanType set to one of the supported scan types.

   function Is_Valid_SCAN_Req_And_Cfm
     (Request : SAP.MLME_Request_Type; Confirm : SAP.MLME_Confirm_Type)
      return Boolean
   with Ghost, Global => null;
   --  Returns True if the `Request` is an MLME-SCAN.request primitive with the
   --  ScanType set to one of the supported scan types, and `Confirm` contains
   --  a valid MLME-SCAN.confirm primitive for the request.

   function Is_Valid_SCAN_Req_And_Cfm
     (Handle : AdaBee.MAC.MLME.SAP.Requests.Service_Handle) return Boolean
   with Ghost, Global => null;

   type Scan_State is private;

   function Is_Valid
     (Scan    : Scan_State;
      Request : SAP.MLME_Request_Type;
      Confirm : SAP.MLME_Confirm_Type) return Boolean
   with Ghost, Global => null;
   --  Check if the given MLME request and confirm objects contain valid
   --  MLME-SCAN.request and MLME-SCAN.confirm primitives, and their contents
   --  are consistent with the scan state.

   function Is_Valid
     (Scan : Scan_State; Handle : AdaBee.MAC.MLME.SAP.Requests.Service_Handle)
      return Boolean
   with Ghost, Global => null;

   procedure Begin_Scan
     (Scan   : out Scan_State;
      Handle : in out AdaBee.MAC.MLME.SAP.Requests.Service_Handle)
   with
     Always_Terminates => False,
     Pre               =>
       Is_Valid_SCAN_Req (Handle)
       and then not SAP.Requests.Confirm_Written (Handle)
       and then PHY.Current_State = Idle,
     Post              =>
       (declare
          Old_PHY_State : constant AdaBee.PHY.State_Kind :=
            AdaBee.PHY.Current_State'Old;
        begin
          (if not SAP.Requests.Is_Null (Handle)
           then
             Is_Valid (Scan, Handle)
             and then AdaBee.PHY.Current_State = Receiving
           else PHY.Current_State = Old_PHY_State));
   --  Begins a new ED scan for the MLME-SCAN.request given in `Handle`.
   --
   --  The PHY may be in any low-power state. If the PHY is sleeping, then this
   --  procedure powers up the PHY before initiating the scan.

   procedure Cancel_Scan
     (Handle : in out AdaBee.MAC.MLME.SAP.Requests.Service_Handle)
   with
     Always_Terminates => False,
     Pre               =>
       Is_Valid_SCAN_Req_And_Cfm (Handle)
       and then AdaBee.PHY.Current_State = Receiving,
     Post              =>
       SAP.Requests.Is_Null (Handle) and then AdaBee.PHY.Current_State = Idle;

   procedure Notify_PHY_Operation_Complete
     (Scan   : in out Scan_State;
      Handle : in out AdaBee.MAC.MLME.SAP.Requests.Service_Handle)
   with
     Always_Terminates => False,
     Pre               =>
       Is_Valid (Scan, Handle) and then AdaBee.PHY.Current_State = Rx_Complete,
     Post              =>
       (if not SAP.Requests.Is_Null (Handle)
        then
          AdaBee.PHY.Current_State = Receiving and then Is_Valid (Scan, Handle)
        else AdaBee.PHY.Current_State = Idle);
   --  Notify the scanner that the PHY has emitted the `Operation_Complete`
   --  event.
   --
   --  If a beacon was received, then this procedure processes it and
   --  re-enables the receiver to continue the scan to the
   --
   --  This saves the ED result for the current channel, then configures the
   --  PHY to start scanning the next channel.
   --
   --  If all channels have been scanned, then the MLME-SCAN.confirm primitive
   --  is set which invalidates `Handle`.

private

   use all type AdaBee.MAC.MLME.SAP.MLME_Request_Kind;
   use all type AdaBee.MAC.MLME.SAP.Scan_Type_Kind;

   Beacon_Scan_Rx_Filters : constant AdaBee.PHY.Filter_Array :=
     [AdaBee.PHY.Allow_Frame_Type_Beacon       => True,
      AdaBee.PHY.Allow_Frame_Type_Data         => False,
      AdaBee.PHY.Allow_Frame_Type_Ack          => False,
      AdaBee.PHY.Allow_Frame_Type_MAC_Command  => False,
      AdaBee.PHY.Allow_Frame_Type_Reserved     => False,
      AdaBee.PHY.Allow_Frame_Type_Multipurpose => False,
      AdaBee.PHY.Allow_Frame_Type_Frak         => False,
      AdaBee.PHY.Allow_Frame_Type_Extended     => False,
      AdaBee.PHY.Allow_Invalid_CRC             => False,
      AdaBee.PHY.Allow_Empty_Packets           => False];

   -----------------------
   -- Is_Valid_SCAN_Req --
   -----------------------

   function Is_Valid_SCAN_Req (Request : SAP.MLME_Request_Type) return Boolean
   is (SAP.Valid_Request (Request)
       and then Request.Kind = MLME_SCAN_Req
       and then Request.SCAN.Scan_Type in Passive);

   function Is_Valid_SCAN_Req
     (Handle : AdaBee.MAC.MLME.SAP.Requests.Service_Handle) return Boolean
   is (not SAP.Requests.Is_Null (Handle)
       and then
         Is_Valid_SCAN_Req (SAP.Requests.Request_Reference (Handle).all));

   -------------------------------
   -- Is_Valid_SCAN_Req_And_Cfm --
   -------------------------------

   function Is_Valid_SCAN_Req_And_Cfm
     (Request : SAP.MLME_Request_Type; Confirm : SAP.MLME_Confirm_Type)
      return Boolean
   is (Is_Valid_SCAN_Req (Request)
       and then SAP.Valid_Confirm (Request, Confirm));

   function Is_Valid_SCAN_Req_And_Cfm
     (Handle : AdaBee.MAC.MLME.SAP.Requests.Service_Handle) return Boolean
   is (not SAP.Requests.Is_Null (Handle)
       and then SAP.Requests.Confirm_Written (Handle)
       and then
         Is_Valid_SCAN_Req_And_Cfm
           (SAP.Requests.Request_Reference (Handle).all,
            SAP.Requests.Confirm_Reference (Handle).all));

   ----------------
   -- Scan_State --
   ----------------

   type Scan_State is record
      Current_Channel : AdaBee.PHY.RF_Channel_Number := 0;
      Rx_Window_End   : AdaBee.Time_Units.Time := 0.0;
   end record;

   --------------
   -- Is_Valid --
   --------------

   function Is_Valid
     (Scan    : Scan_State;
      Request : SAP.MLME_Request_Type;
      Confirm : SAP.MLME_Confirm_Type) return Boolean
   is (Is_Valid_SCAN_Req_And_Cfm (Request, Confirm)
       and then Request.SCAN.Scan_Channels (Scan.Current_Channel) = True
       and then AdaBee.PHY.Channel_Supported (Scan.Current_Channel));

   function Is_Valid
     (Scan : Scan_State; Handle : AdaBee.MAC.MLME.SAP.Requests.Service_Handle)
      return Boolean
   is (Is_Valid_SCAN_Req_And_Cfm (Handle)
       and then
         Is_Valid
           (Scan,
            SAP.Requests.Request_Reference (Handle).all,
            SAP.Requests.Confirm_Reference (Handle).all));

end AdaBee.MAC.MLME.Beacon_Scan;
