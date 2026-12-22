--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0
--

with AdaBee.Crypto;
with AdaBee.MAC.Frames.Beacons;
with AdaBee.MAC.Frames.Headers.Decoders;
with AdaBee.MAC.Frames.Headers.Decoder_Model;
with AdaBee.MAC.Frames.Headers.Encoder_Model;
with AdaBee.MAC.Frames.Info_Elements.Headers;
with AdaBee.MAC.Frames.Info_Elements.Payloads;
with AdaBee.MAC.Frames.Layouts;
with AdaBee.MAC.Frames.Payloads;
with AdaBee.MAC.Frames.MAC_Commands.Beacon_Requests;
with AdaBee.MAC.MLME.Metrics;
with AdaBee.MAC.MLME.PIB;
with AdaBee.MAC.MLME.SAP;
with AdaBee.MAC.MLME.Security_Procedures;
with AdaBee.MAC.MLME.SAP.Indications;
with AdaBee.PHY_Constants;

with Adabee_Mlme_Config;

package body AdaBee.MAC.MLME.Beacon_Scan
  with SPARK_Mode
is

   use type AdaBee.PHY.Filter_Array;
   use type AdaBee.MAC.Frames.Headers.PAN_ID_Field;
   use type AdaBee.MAC.Frames.Headers.Variant_Address;
   use all type AdaBee.MAC.MLME.SAP.MLME_Confirm_Kind;
   use all type AdaBee.MAC.MLME.SAP.Beacon_Type_Kind;
   use all type AdaBee.MAC.Frames.Headers.Frame_Type_Field;
   use all type AdaBee.MAC.Frames.Headers.Frame_Version_Field;

   type Relaxed_Basic_PAN_Descriptor_Type is
     new AdaBee.MAC.MLME.SAP.Basic_PAN_Descriptor_Type
   with Relaxed_Initialization;

   procedure Initialize_SCAN_Cfm
     (Request : in out AdaBee.MAC.MLME.SAP.Requests.Service_Handle)
   with
     Inline,
     Pre  =>
       Is_Valid_SCAN_Req (Request)
       and then not SAP.Requests.Confirm_Written (Request),
     Post =>
       not SAP.Requests.Is_Null (Request)
       and then Is_Valid_SCAN_Req_And_Cfm (Request)
       and then
         SAP.Requests.Confirm_Reference (Request).all.SCAN.Status = No_Beacon;
   --  Writes an initial MLME-SCAN.confirm primitive to the `Request` handle

   procedure Process_Received_Packet
     (Scan        : Scan_State;
      Handle      : in out AdaBee.MAC.MLME.SAP.Requests.Service_Handle;
      Rx_Frame    : in out Byte_Array;
      Rx_Metadata : AdaBee.PHY.Receive_Metadata)
   with
     Inline,
     Always_Terminates => False,
     Pre               =>
       Is_Valid (Scan, Handle)
       and then Rx_Frame'First = 1
       and then Rx_Frame'Last in 1 .. AdaBee.PHY_Constants.Max_PHY_Packet_Size,
     Post              => Is_Valid (Scan, Handle);
   --  Reads the received Beacon frame from the PHY, decodes it, and either
   --  stores its PAN information in the MLME-SCAN.confirm or issues an
   --  MLME-BEACON-NOTIFY.indication primitive, depending on the value of
   --  the macAutoRequest PIB attribute.

   procedure Mark_Current_Channel_Unscanned
     (Scan   : Scan_State;
      Handle : in out AdaBee.MAC.MLME.SAP.Requests.Service_Handle)
   with
     Global => null,
     Pre    =>
       Is_Valid (Scan, Handle) and then Current_Scan_Type (Handle) /= Passive,
     Post   =>
       Current_Scan_Type (Handle) = Current_Scan_Type (Handle)'Old
       and then Is_Valid (Scan, Handle);
   --  Update the MLME-SCAN.confirm primitive to mark the current channel as
   --  unscanned.

   procedure Schedule_Beacon_Request_Transmit
   with
     Global =>
       (Input  =>
          (AdaBee.MAC.MLME.Unslotted_CSMA_CA.CSMA_CA_State,
           AdaBee.PHY.PIB_Attributes),
        In_Out =>
          (AdaBee.MAC.MLME.PIB.DB,
           AdaBee.PHY.Radio_Device,
           AdaBee.PHY.Radio_Clock,
           AdaBee.PHY.Radio_State)),
     Pre    =>
       AdaBee.PHY.Current_State = Idle
       and then Unslotted_CSMA_CA.Current_State = In_Progress,
     Post   => AdaBee.PHY.Current_State = Transmitting;
   --  Schedule a Beacon Request packet to be transmitted at the next earliest
   --  time allowed by the CSMA-CA algorithm.

   procedure Start_Passive_Scan_On_Current_Channel
     (Scan   : in out Scan_State;
      Handle : AdaBee.MAC.MLME.SAP.Requests.Service_Handle)
   with
     Inline,
     Pre  =>
       Is_Valid_SCAN_Req (Handle)
       and then AdaBee.PHY.Channel_Supported (Scan.Current_Channel)
       and then AdaBee.PHY.Current_State = Idle,
     Post =>
       AdaBee.PHY.Current_State = Receiving
       and then AdaBee.PHY.Get_Receive_Filters = Beacon_Scan_Rx_Filters
       and then Scan.Current_Channel = Scan'Old.Current_Channel;
   --  Starts a new passive scan on the PHY for the current channel
   --
   --  For a passive scan, this enables the PHY receiver on the current channel
   --  for the duration configured in the MLME-SCAN.request primitive stored
   --  in the `Handle`.

   procedure Start_Active_Scan_On_Current_Channel (Scan : Scan_State)
   with
     Inline,
     Pre  =>
       AdaBee.PHY.Channel_Supported (Scan.Current_Channel)
       and then AdaBee.PHY.Current_State = Idle,
     Post =>
       AdaBee.PHY.Current_State = Transmitting
       and then Unslotted_CSMA_CA.Current_State = In_Progress;
   --  Starts a new active scan on the PHY for the current channel
   --
   --  For a scan, this configures the PHY to the current channel, then
   --  schedules the transmission of the Beacon Request frame using CSMA-CA
   --  channel access.

   procedure Start_Scan_On_Next_Channel
     (Scan   : in out Scan_State;
      Handle : in out AdaBee.MAC.MLME.SAP.Requests.Service_Handle)
   with
     Inline,
     Always_Terminates => False,
     Pre               =>
       Is_Valid_SCAN_Req_And_Cfm (Handle)
       and then AdaBee.PHY.Current_State = Idle,
     Post              =>
       (if not SAP.Requests.Is_Null (Handle) then Is_Valid (Scan, Handle))

       and then
         (declare
            Old_PHY_State : constant AdaBee.PHY.State_Kind :=
              AdaBee.PHY.Current_State'Old;
          begin
            (if SAP.Requests.Is_Null (Handle)
             then AdaBee.PHY.Current_State = Old_PHY_State
             else Valid_PHY_Active_State (Handle)));
   --  Searches for the next channel to scan, and initiates the scan on the PHY
   --  if one is found.
   --
   --  This iterates through each RF channel, starting at Scan.Current_Channel,
   --  and searches for the next channel that is both requested in the
   --  MLME-SCAN.request primitive and is supported by the PHY. If one is
   --  found, then it starts a scan of that channel on the PHY.
   --
   --  If a channel is found that is requested in the MLME-SCAN.request but is
   --  not supported by the PHY, then it is marked as an unscanned channel in
   --  the MLME-SCAN.confirm and the search is continued.
   --
   --  If no channel is found, then the MLME-SCAN.confirm primitive is sent
   --  with its current contents.

   procedure Build_Basic_PAN_Descriptor
     (Rx_Frame             : Byte_Array;
      Rx_Metadata          : AdaBee.PHY.Receive_Metadata;
      Rx_Channel           : AdaBee.PHY.RF_Channel_Number;
      MHR                  : AdaBee.MAC.Frames.Headers.Valid_MAC_Header;
      Layout               : AdaBee.MAC.Frames.Layouts.Frame_Layout;
      Security_Status      : Status_Code;
      PAN_Descriptor       : out AdaBee.MAC.MLME.SAP.Basic_PAN_Descriptor_Type;
      Status               : out Status_Code;
      Beacon_Payload_First : out Positive;
      Beacon_Payload_Last  : out Natural)
   with
     Relaxed_Initialization => (PAN_Descriptor, Layout),
     Global                 => null,
     Pre                    =>
       not PAN_Descriptor'Constrained
       and then Rx_Frame'Length <= AdaBee.PHY_Constants.Max_PHY_Packet_Size
       and then Frames.Headers.Decoder_Model.Is_MHR_Valid (Rx_Frame)
       and then
         Rx_Frame'Length
         >= Frames.Headers.Encoder_Model.MHR_Length_Excluding_IEs (MHR)
       and then
         Frames.Headers.Encoder_Model.MHR_Equal_Excluding_IEs (MHR, Rx_Frame)
       and then MHR.Frame_Type = Beacon
       and then Layout.Header_IEs_First'Initialized
       and then Layout.Header_IEs_Last'Initialized
       and then Layout.MAC_Payload_First'Initialized
       and then Layout.MAC_Payload_Last'Initialized
       and then Layout.MAC_Payload_Last_Before_MIC'Initialized
       and then
         Frames.Layouts.Formal_Model.MAC_Header_Layout_Matches_Model
           (Rx_Frame, Layout)
       and then
         Frames.Layouts.Formal_Model.MAC_Payload_Layout_Matches_Model
           (Rx_Frame, Layout)
       and then
         Frames.Layouts.Formal_Model.Layout_Header_IEs_Valid (Rx_Frame, Layout)
       and then
         (if Security_Status = Success
          then
            Frames.Headers.Decoder_Model.Is_Payload_IE_Valid (Rx_Frame)
            and then Layout'Initialized
            and then
              Frames.Layouts.Formal_Model.Layout_Matches_Model
                (Rx_Frame, Layout)
            and then
              (if Frames.Headers.Decoder_Model.Is_Payload_IE_Present (Rx_Frame)
               then
                 Frames
                   .Info_Elements
                   .Payloads
                   .Payload_And_Nested_IE_Lists_Valid
                      (Rx_Frame
                         (Layout.MAC_Payload_First
                          .. Layout.Payload_IEs_Last)))),
     Contract_Cases         =>
       (MHR.Frame_Version = IEEE_802_15_4                              =>
          (if Status = Success
           then PAN_Descriptor.Beacon_Type = Enhanced_Beacon),
        (MHR.Frame_Version in IEEE_802_15_4_2003 | IEEE_802_15_4_2006) =>
          (if Status = Success then PAN_Descriptor.Beacon_Type = Beacon)),
     Post                   =>
       PAN_Descriptor'Initialized
       and then
         (if Status = Success
          then
            MHR.Source_PAN_ID.Present
            and then PAN_Descriptor.Coord_PAN_ID = MHR.Source_PAN_ID.PAN_ID
            and then PAN_Descriptor.Coord_Address = MHR.Source_Address)
       and then
         (if Status = Success and then Security_Status = Success
          then
            (if Beacon_Payload_First <= Beacon_Payload_Last
             then
               Frames.Layouts.Has_Frame_Payload (Layout)
               and then
                 Beacon_Payload_First
                 in Layout.Frame_Payload_First .. Layout.Frame_Payload_Last
               and then
                 Beacon_Payload_Last
                 in Layout.Frame_Payload_First .. Layout.Frame_Payload_Last));

   procedure Build_PAN_Descriptor
     (Rx_Frame        : Byte_Array;
      Rx_Metadata     : AdaBee.PHY.Receive_Metadata;
      Rx_Channel      : AdaBee.PHY.RF_Channel_Number;
      MHR             : AdaBee.MAC.Frames.Headers.Valid_MAC_Header;
      Layout          : AdaBee.MAC.Frames.Layouts.Frame_Layout;
      Security_Status : Status_Code;
      PAN_Descriptor  : out AdaBee.MAC.MLME.SAP.PAN_Descriptor_Type;
      Status          : out Status_Code)
   with
     Relaxed_Initialization => (PAN_Descriptor, Layout),
     Global                 => null,
     Pre                    =>
       Rx_Frame'Length <= AdaBee.PHY_Constants.Max_PHY_Packet_Size
       and then Frames.Headers.Decoder_Model.Is_MHR_Valid (Rx_Frame)
       and then
         Rx_Frame'Length
         >= Frames.Headers.Encoder_Model.MHR_Length_Excluding_IEs (MHR)
       and then
         Frames.Headers.Encoder_Model.MHR_Equal_Excluding_IEs (MHR, Rx_Frame)
       and then MHR.Frame_Type = Beacon
       and then Layout.Header_IEs_First'Initialized
       and then Layout.Header_IEs_Last'Initialized
       and then Layout.MAC_Payload_First'Initialized
       and then Layout.MAC_Payload_Last'Initialized
       and then Layout.MAC_Payload_Last_Before_MIC'Initialized
       and then
         Frames.Layouts.Formal_Model.MAC_Header_Layout_Matches_Model
           (Rx_Frame, Layout)
       and then
         Frames.Layouts.Formal_Model.MAC_Payload_Layout_Matches_Model
           (Rx_Frame, Layout)
       and then
         Frames.Layouts.Formal_Model.Layout_Header_IEs_Valid (Rx_Frame, Layout)
       and then
         (if Security_Status = Success
          then
            Frames.Headers.Decoder_Model.Is_Payload_IE_Valid (Rx_Frame)
            and then Layout'Initialized
            and then
              Frames.Layouts.Formal_Model.Layout_Matches_Model
                (Rx_Frame, Layout)
            and then
              (if Frames.Headers.Decoder_Model.Is_Payload_IE_Present (Rx_Frame)
               then
                 Frames
                   .Info_Elements
                   .Payloads
                   .Payload_And_Nested_IE_Lists_Valid
                      (Rx_Frame
                         (Layout.MAC_Payload_First
                          .. Layout.Payload_IEs_Last)))),
     Contract_Cases         =>
       (MHR.Frame_Version = IEEE_802_15_4                              =>
          (if Status = Success
           then PAN_Descriptor.PAN_Info.Beacon_Type = Enhanced_Beacon),
        (MHR.Frame_Version in IEEE_802_15_4_2003 | IEEE_802_15_4_2006) =>
          (if Status = Success
           then PAN_Descriptor.PAN_Info.Beacon_Type = Beacon)),
     Post                   =>
       PAN_Descriptor'Initialized
       and then
         (if Status = Success
          then
            SAP.Is_Valid_PAN_Descriptor (PAN_Descriptor)
            and then MHR.Source_PAN_ID.Present
            and then
              PAN_Descriptor.PAN_Info.Coord_PAN_ID = MHR.Source_PAN_ID.PAN_ID
            and then
              PAN_Descriptor.PAN_Info.Coord_Address = MHR.Source_Address);
   --  Build a PAN Descriptor from the content of a received Beacon frame.

   procedure Copy_Beacon_IEs_And_Payload
     (Rx_Frame              : Byte_Array;
      Layout                : AdaBee.MAC.Frames.Layouts.Frame_Layout;
      Target                : out Byte_Array;
      Copy_MAC_Payload_Data : Boolean;
      Beacon_Payload_First  : Positive;
      Beacon_Payload_Length : in out SAP.PAN_Descriptor_Payload_Length_Number;
      Header_IEs_Length     : out SAP.PAN_Descriptor_Payload_Length_Number;
      Payload_IEs_Length    : out SAP.PAN_Descriptor_Payload_Length_Number)
   with
     Inline,
     Relaxed_Initialization => (Target, Layout),
     Pre                    =>
       Target'First = 1
       and then Target'Last = MLME.SAP.Max_Beacon_Frame_Payload_Size
       and then
         Rx_Frame'Length
         in Frames.Min_MHR_Length
          + Frames.FCS_Length
          .. AdaBee.PHY_Constants.Max_PHY_Packet_Size
       and then Layout.Header_IEs_First'Initialized
       and then Layout.Header_IEs_Last'Initialized
       and then Layout.MAC_Payload_First'Initialized
       and then Layout.MAC_Payload_Last'Initialized
       and then Layout.MAC_Payload_Last_Before_MIC'Initialized
       and then
         (if Frames.Layouts.Has_Header_IEs (Layout)
          then
            Layout.Header_IEs_First >= Rx_Frame'First + Frames.Min_MHR_Length
            and then
              Layout.Header_IEs_Last <= Rx_Frame'Last - Frames.FCS_Length
            and then Layout.Header_IEs_First in Rx_Frame'Range
            and then Layout.Header_IEs_Last in Rx_Frame'Range
            and then
              Frames.Info_Elements.Headers.Lists.Formal_Model.Valid_IE_List
                (Rx_Frame (Layout.Header_IEs_First .. Layout.Header_IEs_Last)))
       and then
         (if Copy_MAC_Payload_Data
          then
            Layout'Initialized
            and then
              (if Frames.Layouts.Has_Payload_IEs (Layout)
               then
                 Layout.MAC_Payload_First
                 >= Rx_Frame'First + Frames.Min_MHR_Length
                 and then
                   Layout.Payload_IEs_Last <= Rx_Frame'Last - Frames.FCS_Length
                 and then
                   (if Frames.Layouts.Has_Header_IEs (Layout)
                    then Layout.MAC_Payload_First > Layout.Header_IEs_Last)
                 and then Layout.MAC_Payload_First in Rx_Frame'Range
                 and then Layout.Payload_IEs_Last in Rx_Frame'Range
                 and then
                   (if Frames.Layouts.Has_Payload_IEs (Layout)
                    then
                      Layout.MAC_Payload_First > Layout.Header_IEs_Last
                      and then
                        Frames
                          .Info_Elements
                          .Payloads
                          .Payload_And_Nested_IE_Lists_Valid
                             (Rx_Frame
                                (Layout.MAC_Payload_First
                                 .. Layout.Payload_IEs_Last))))
            and then
              (if Beacon_Payload_Length > 0
               then
                 Beacon_Payload_First >= Rx_Frame'First + Frames.Min_MHR_Length
                 and then Beacon_Payload_First in Rx_Frame'Range
                 and then
                   Beacon_Payload_First <= Rx_Frame'Last - Frames.FCS_Length
                 and then
                   Beacon_Payload_Length
                   <= (Rx_Frame'Last
                       - (Beacon_Payload_First + Frames.FCS_Length))
                      + 1
                 and then
                   (if Frames.Layouts.Has_Header_IEs (Layout)
                    then Beacon_Payload_First > Layout.Header_IEs_Last)
                 and then
                   (if Frames.Layouts.Has_Payload_IEs (Layout)
                    then Beacon_Payload_First > Layout.Payload_IEs_Last))),
     Contract_Cases         =>
       (Copy_MAC_Payload_Data     =>
          Payload_IEs_Length = Frames.Layouts.Payload_IEs_Length (Layout)
          and then Beacon_Payload_Length = Beacon_Payload_Length'Old,

        not Copy_MAC_Payload_Data =>
          Payload_IEs_Length = 0 and then Beacon_Payload_Length = 0),
     Post                   =>
       Target'Initialized
       and then
         Header_IEs_Length + Payload_IEs_Length + Beacon_Payload_Length
         <= Target'Length
       and then Header_IEs_Length = Frames.Layouts.Header_IEs_Length (Layout)
       and then
         (if Header_IEs_Length > 0
          then
            Frames.Info_Elements.Headers.Lists.Formal_Model.Valid_IE_List
              (Target (1 .. Header_IEs_Length)))
       and then
         (if Payload_IEs_Length > 0
          then
            Frames.Info_Elements.Payloads.Payload_And_Nested_IE_Lists_Valid
              (Target
                 (1 + Header_IEs_Length
                  .. Header_IEs_Length + Payload_IEs_Length)));
   --  Copy the HeaderIeList, PayloadIeList, and BeaconPayload fields from
   --  the received MAC frame to the Target buffer.
   --
   --  The PayloadIeList and BeaconPayload fields are copied if and only if
   --  Copy_MAC_Payload_Data is True.

   procedure Send_Beacon_Notify_Indication
     (Rx_Frame        : Byte_Array;
      Rx_Metadata     : AdaBee.PHY.Receive_Metadata;
      Rx_Channel      : AdaBee.PHY.RF_Channel_Number;
      MHR             : AdaBee.MAC.Frames.Headers.Valid_MAC_Header;
      Layout          : AdaBee.MAC.Frames.Layouts.Frame_Layout;
      Security_Status : Status_Code)
   with
     Always_Terminates      => False,
     Relaxed_Initialization => Layout,
     Global                 =>
       (In_Out => AdaBee.MAC.MLME.SAP.Indications.Transaction_Queue),
     Pre                    =>
       Rx_Frame'Length <= AdaBee.PHY_Constants.Max_PHY_Packet_Size
       and then Frames.Headers.Decoder_Model.Is_MHR_Valid (Rx_Frame)
       and then
         Rx_Frame'Length
         >= Frames.Headers.Encoder_Model.MHR_Length_Excluding_IEs (MHR)
       and then
         Frames.Headers.Encoder_Model.MHR_Equal_Excluding_IEs (MHR, Rx_Frame)
       and then MHR.Frame_Type = Beacon
       and then Layout.Header_IEs_First'Initialized
       and then Layout.Header_IEs_Last'Initialized
       and then Layout.MAC_Payload_First'Initialized
       and then Layout.MAC_Payload_Last'Initialized
       and then Layout.MAC_Payload_Last_Before_MIC'Initialized
       and then
         Frames.Layouts.Formal_Model.MAC_Header_Layout_Matches_Model
           (Rx_Frame, Layout)
       and then
         Frames.Layouts.Formal_Model.MAC_Payload_Layout_Matches_Model
           (Rx_Frame, Layout)
       and then
         Frames.Layouts.Formal_Model.Layout_Header_IEs_Valid (Rx_Frame, Layout)
       and then
         (if Security_Status = Success
          then
            Frames.Headers.Decoder_Model.Is_Payload_IE_Valid (Rx_Frame)
            and then Layout'Initialized
            and then
              Frames.Layouts.Formal_Model.Layout_Matches_Model
                (Rx_Frame, Layout)
            and then
              (if Frames.Headers.Decoder_Model.Is_Payload_IE_Present (Rx_Frame)
               then
                 Frames
                   .Info_Elements
                   .Payloads
                   .Payload_And_Nested_IE_Lists_Valid
                      (Rx_Frame
                         (Layout.MAC_Payload_First
                          .. Layout.Payload_IEs_Last))));

   procedure Lemma_PAN_Descriptor_List_Append
     (PAN_Descriptor_List : SAP.Basic_PAN_Descriptor_Array;
      Nb_PAN_Descriptors  : Natural)
   with
     Ghost,
     Pre  =>
       Nb_PAN_Descriptors < PAN_Descriptor_List'Length
       and then PAN_Descriptor_List'First = 1
       and then
         SAP.Unique_PAN_Descriptors
           (PAN_Descriptor_List (1 .. Nb_PAN_Descriptors))
       and then
         (for all I in 1 .. Nb_PAN_Descriptors =>
            PAN_Descriptor_List (I).Coord_PAN_ID
            /= PAN_Descriptor_List (Nb_PAN_Descriptors + 1).Coord_PAN_ID
            or else
              PAN_Descriptor_List (I).Coord_Address
              /= PAN_Descriptor_List (Nb_PAN_Descriptors + 1).Coord_Address),
     Post =>
       SAP.Unique_PAN_Descriptors
         (PAN_Descriptor_List (1 .. Nb_PAN_Descriptors + 1));

   ----------------
   -- Begin_Scan --
   ----------------

   procedure Begin_Scan
     (Scan   : out Scan_State;
      Handle : in out AdaBee.MAC.MLME.SAP.Requests.Service_Handle) is
   begin
      Initialize_SCAN_Cfm (Handle);

      Scan :=
        (Current_Channel => AdaBee.PHY.RF_Channel_Number'First,
         Rx_Window_End   => 0.0);

      Start_Scan_On_Next_Channel (Scan, Handle);
   end Begin_Scan;

   --------------------------------
   -- Build_Basic_PAN_Descriptor --
   --------------------------------

   procedure Build_Basic_PAN_Descriptor
     (Rx_Frame             : Byte_Array;
      Rx_Metadata          : AdaBee.PHY.Receive_Metadata;
      Rx_Channel           : AdaBee.PHY.RF_Channel_Number;
      MHR                  : AdaBee.MAC.Frames.Headers.Valid_MAC_Header;
      Layout               : AdaBee.MAC.Frames.Layouts.Frame_Layout;
      Security_Status      : Status_Code;
      PAN_Descriptor       : out AdaBee.MAC.MLME.SAP.Basic_PAN_Descriptor_Type;
      Status               : out Status_Code;
      Beacon_Payload_First : out Positive;
      Beacon_Payload_Last  : out Natural)
   is
      use all type AdaBee.MAC.Frames.Headers.Security_Enabled_Field;
      use all type AdaBee.MAC.Frames.Headers.Security_Level_Field;

      Unused_1 : Positive;
      Unused_2 : Natural;

      Frame_Payload_First : Positive;
      Frame_Payload_Last  : Natural;

      GTS_Spec : Frames.Beacons.GTS_Specification_Field
      with Relaxed_Initialization;

   begin
      --  Source PAN ID is required to be present so that we can record it in
      --  the Coord_PAN_ID field.

      if not MHR.Source_PAN_ID.Present then
         Status := Malformed_Frame;
         Beacon_Payload_First := 1;
         Beacon_Payload_Last := 0;
         PAN_Descriptor := SAP.Default_Basic_PAN_Descriptor;
         return;
      end if;

      --  Set the discriminant of the PAN descriptor.
      --
      --  The other fields uninitialized, as they are set later.
      --
      --  Note that SPARK RM 4.3(1) does not allow the box notation to be used
      --  on an object that has Relaxed_Initialization; it requires the *type*
      --  (PAN_Descriptor_Type in this case) to have Relaxed_Initialization.
      --  Since PAN_Descriptor_Type does not have Relaxed_Initialization, we
      --  work around this here by using the type
      --  Relaxed_Basic_PAN_Descriptor_Type as an intermediary.

      case MHR.Frame_Version is
         when IEEE_802_15_4                           =>
            PAN_Descriptor :=
              SAP.Basic_PAN_Descriptor_Type
                (Relaxed_Basic_PAN_Descriptor_Type'
                   (Beacon_Type => Enhanced_Beacon, others => <>));

         when IEEE_802_15_4_2003 | IEEE_802_15_4_2006 =>
            PAN_Descriptor :=
              SAP.Basic_PAN_Descriptor_Type
                (Relaxed_Basic_PAN_Descriptor_Type'
                   (Beacon_Type => Beacon, others => <>));
      end case;

      PAN_Descriptor.Coord_PAN_ID := MHR.Source_PAN_ID.PAN_ID;
      PAN_Descriptor.Coord_Address := MHR.Source_Address;
      PAN_Descriptor.Channel_Number := Rx_Channel;
      PAN_Descriptor.Link_Quality := Rx_Metadata.LQI;
      PAN_Descriptor.Timestamp := Rx_Metadata.Timestamps.Preamble_Start;
      PAN_Descriptor.RSSI := Rx_Metadata.RSSI;
      PAN_Descriptor.Security_Status := Security_Status;

      if MHR.Aux_Security_Header.Security_Enabled = Disabled then
         PAN_Descriptor.Security_Params := (Security_Level => None);
      else
         case MHR.Aux_Security_Header.Security_Level is
            when None        =>
               PAN_Descriptor.Security_Params := (Security_Level => None);

            when MIC_32      =>
               PAN_Descriptor.Security_Params :=
                 (Security_Level => MIC_32,
                  Key_ID         => MHR.Aux_Security_Header.Key_ID);

            when MIC_64      =>
               PAN_Descriptor.Security_Params :=
                 (Security_Level => MIC_64,
                  Key_ID         => MHR.Aux_Security_Header.Key_ID);

            when MIC_128     =>
               PAN_Descriptor.Security_Params :=
                 (Security_Level => MIC_128,
                  Key_ID         => MHR.Aux_Security_Header.Key_ID);

            when ENC_MIC_32  =>
               PAN_Descriptor.Security_Params :=
                 (Security_Level => ENC_MIC_32,
                  Key_ID         => MHR.Aux_Security_Header.Key_ID);

            when ENC_MIC_64  =>
               PAN_Descriptor.Security_Params :=
                 (Security_Level => ENC_MIC_64,
                  Key_ID         => MHR.Aux_Security_Header.Key_ID);

            when ENC_MIC_128 =>
               PAN_Descriptor.Security_Params :=
                 (Security_Level => ENC_MIC_128,
                  Key_ID         => MHR.Aux_Security_Header.Key_ID);
         end case;
      end if;

      --  For legacy beacon frames, extract the superframe specification and
      --  GTS info from the MAC Payload field.

      if PAN_Descriptor.Beacon_Type = Beacon then

         Frame_Payload_First := Layout.MAC_Payload_First;

         if MHR.Aux_Security_Header.Security_Enabled = Enabled then
            Frame_Payload_Last :=
              Layout.MAC_Payload_Last
              - Natural
                  (Frames.Payloads.MIC_Length_LUT
                     (MHR.Aux_Security_Header.Security_Level));
         else
            Frame_Payload_Last := Layout.MAC_Payload_Last;
         end if;

         Frames.Beacons.Decode_Legacy_Beacon_Info
           (Frame_Payload              =>
              Rx_Frame (Frame_Payload_First .. Frame_Payload_Last),
            Superframe_Spec            => PAN_Descriptor.Superframe_Spec,
            GTS_Spec                   => GTS_Spec,
            Pending_Address_Spec       => PAN_Descriptor.Pending_Address_Spec,
            Pending_Short_Addresses    =>
              PAN_Descriptor.Pending_Short_Addresses,
            Pending_Extended_Addresses =>
              PAN_Descriptor.Pending_Extended_Addresses,
            Beacon_Payload_First       => Beacon_Payload_First,
            Beacon_Payload_Last        => Beacon_Payload_Last,
            Result                     => Status);

         if Status /= Success then
            --  Initialize remaining fields to prove initialization of
            --  the PAN_Descriptor

            PAN_Descriptor.Superframe_Spec :=
              (Beacon_Order       => 0,
               Superframe_Order   => 0,
               Final_CAP_Slot     => 0,
               BLE                => False,
               Reserved           => 0,
               PAN_Coordinator    => False,
               Association_Permit => False);
            PAN_Descriptor.Pending_Address_Spec := (others => <>);
            PAN_Descriptor.Pending_Short_Addresses := [others => 0];
            PAN_Descriptor.Pending_Extended_Addresses := [others => 0];
            PAN_Descriptor.GTS_Permit := False;
            pragma Assert (PAN_Descriptor'Initialized);

         else
            PAN_Descriptor.GTS_Permit := GTS_Spec.GTS_Permit;

            pragma
              Assert
                (if Beacon_Payload_First <= Beacon_Payload_Last
                 then
                   Beacon_Payload_First
                   in Layout.MAC_Payload_First .. Layout.MAC_Payload_Last
                   and then
                     Beacon_Payload_Last
                     in Layout.MAC_Payload_First .. Layout.MAC_Payload_Last);
         end if;
      elsif Security_Status = Success then
         Status := Success;
         Beacon_Payload_First := Layout.Frame_Payload_First;
         Beacon_Payload_Last := Layout.Frame_Payload_Last;
      else
         --  If the unsecuring process failed, then don't expose the Beacon
         --  payload as it might be encrypted.

         Status := Success;
         Beacon_Payload_First := 1;
         Beacon_Payload_Last := 0;
      end if;
   end Build_Basic_PAN_Descriptor;

   --------------------------
   -- Build_PAN_Descriptor --
   --------------------------

   procedure Build_PAN_Descriptor
     (Rx_Frame        : Byte_Array;
      Rx_Metadata     : AdaBee.PHY.Receive_Metadata;
      Rx_Channel      : AdaBee.PHY.RF_Channel_Number;
      MHR             : AdaBee.MAC.Frames.Headers.Valid_MAC_Header;
      Layout          : AdaBee.MAC.Frames.Layouts.Frame_Layout;
      Security_Status : Status_Code;
      PAN_Descriptor  : out AdaBee.MAC.MLME.SAP.PAN_Descriptor_Type;
      Status          : out Status_Code)
   is
      pragma
        Annotate
          (GNATprove,
           Hide_Info,
           "Expression_Function_Body",
           Frames.Info_Elements.Headers.Lists.Formal_Model.Valid_IE_List);

      Beacon_Payload_First : Natural;
      Beacon_Payload_Last  : Natural;

   begin

      --  Mutable discriminants of actual parameters of mode OUT
      --  (PAN_Descriptor.PAN_Info in this case) need to be initialized before
      --  the call (the call to Build_Basic_PAN_Descriptor here).
      --
      --  Here, we only initialize the discriminant (Beacon_Type) to satisfy
      --  the check, and leave the other fields uninitialized, since they will
      --  be ovewritten anyway.

      PAN_Descriptor.PAN_Info :=
        SAP.Basic_PAN_Descriptor_Type
          (Relaxed_Basic_PAN_Descriptor_Type'
             (Beacon_Type => Beacon, others => <>));

      Build_Basic_PAN_Descriptor
        (Rx_Frame             => Rx_Frame,
         Rx_Metadata          => Rx_Metadata,
         Rx_Channel           => Rx_Channel,
         MHR                  => MHR,
         Layout               => Layout,
         Security_Status      => Security_Status,
         PAN_Descriptor       => PAN_Descriptor.PAN_Info,
         Status               => Status,
         Beacon_Payload_First => Beacon_Payload_First,
         Beacon_Payload_Last  => Beacon_Payload_Last);

      if Status = Success then

         --  The MAC Payload content (payload IEs and Beacon Payload
         --  sub-fields) are only copied if security processing succeeded since
         --  that part of the payload might have been encrypted.

         if Security_Status = Success
           and then Beacon_Payload_First <= Beacon_Payload_Last
         then
            PAN_Descriptor.Beacon_Payload_Length :=
              (Beacon_Payload_Last - Beacon_Payload_First) + 1;
         else
            PAN_Descriptor.Beacon_Payload_Length := 0;
         end if;

         Copy_Beacon_IEs_And_Payload
           (Rx_Frame              => Rx_Frame,
            Layout                => Layout,
            Target                => PAN_Descriptor.Payload,
            Copy_MAC_Payload_Data => Security_Status = Success,
            Beacon_Payload_First  => Beacon_Payload_First,
            Beacon_Payload_Length => PAN_Descriptor.Beacon_Payload_Length,
            Header_IEs_Length     => PAN_Descriptor.Header_IEs_Length,
            Payload_IEs_Length    => PAN_Descriptor.Payload_IEs_Length);

         pragma Assert (PAN_Descriptor'Initialized);

         SAP.Lemma_Valid_PAN_Descriptor (PAN_Descriptor, PAN_Descriptor);
      else
         PAN_Descriptor := SAP.Default_PAN_Descriptor;
      end if;
   end Build_PAN_Descriptor;

   ---------------------------------
   -- Copy_Beacon_IEs_And_Payload --
   ---------------------------------

   procedure Copy_Beacon_IEs_And_Payload
     (Rx_Frame              : Byte_Array;
      Layout                : AdaBee.MAC.Frames.Layouts.Frame_Layout;
      Target                : out Byte_Array;
      Copy_MAC_Payload_Data : Boolean;
      Beacon_Payload_First  : Positive;
      Beacon_Payload_Length : in out SAP.PAN_Descriptor_Payload_Length_Number;
      Header_IEs_Length     : out SAP.PAN_Descriptor_Payload_Length_Number;
      Payload_IEs_Length    : out SAP.PAN_Descriptor_Payload_Length_Number)
   is
      F : Positive
      with Ghost;

      L              : Natural;
      Payload_Length : Natural;
   begin
      --  Copy the header IEs

      Payload_Length := Frames.Layouts.Header_IEs_Length (Layout);
      Header_IEs_Length := Payload_Length;

      Target (1 .. Payload_Length) :=
        Rx_Frame (Layout.Header_IEs_First .. Layout.Header_IEs_Last);

      if Copy_MAC_Payload_Data then

         --  Copy the payload IEs

         Payload_IEs_Length := Frames.Layouts.Payload_IEs_Length (Layout);

         Target (Payload_Length + 1 .. Payload_Length + Payload_IEs_Length) :=
           Rx_Frame (Layout.MAC_Payload_First .. Layout.Payload_IEs_Last);

         Payload_Length := Payload_Length + Payload_IEs_Length;

         --  Copy the Beacon Payload

         L := Natural (Beacon_Payload_Length);

         Target (Payload_Length + 1 .. Payload_Length + L) :=
           Rx_Frame (Beacon_Payload_First .. Beacon_Payload_First + (L - 1));

         Payload_Length := Payload_Length + L;
      else
         Payload_IEs_Length := 0;
         Beacon_Payload_Length := 0;
      end if;

      --  Initialize any unused parts of the Payload

      if Payload_Length < Target'Last then
         Target (Payload_Length + 1 .. Target'Last) := [others => 0];
      end if;

      pragma Assert (Target'Initialized);

      if Frames.Layouts.Has_Header_IEs (Layout) then
         pragma
           Assert
             (Frames.Info_Elements.Headers.Lists.Formal_Model.IE_List_Length
                (Rx_Frame (Layout.Header_IEs_First .. Layout.Header_IEs_Last))
              <= Natural (Header_IEs_Length));

         Frames
           .Info_Elements
           .Headers
           .Lemmas
           .Lemma_IE_List_Length_Implies_Terminated
              (Rx_Frame (Layout.Header_IEs_First .. Layout.Header_IEs_Last),
               Layout.Header_IEs_First);

         pragma
           Assert
             (Target (1 .. Natural (Header_IEs_Length))
              = Rx_Frame (Layout.Header_IEs_First .. Layout.Header_IEs_Last));

         Frames.Info_Elements.Headers.Lemmas.Lemma_Valid_IE_List_Preserved
           (B1 => Rx_Frame (Layout.Header_IEs_First .. Layout.Header_IEs_Last),
            B2 => Target (1 .. Natural (Header_IEs_Length)),
            X1 => Layout.Header_IEs_First,
            X2 => 1);

         pragma
           Assert_And_Cut
             (Frames.Info_Elements.Headers.Lists.Formal_Model.Valid_IE_List
                (Target (1 .. Natural (Header_IEs_Length))));
      end if;

      if Copy_MAC_Payload_Data and then Frames.Layouts.Has_Payload_IEs (Layout)
      then
         pragma
           Assert
             (Frames.Info_Elements.Payloads.Lists.Formal_Model.IE_List_Length
                (Rx_Frame
                   (Layout.MAC_Payload_First .. Layout.Payload_IEs_Last))
              <= Natural (Payload_IEs_Length));

         Frames
           .Info_Elements
           .Payloads
           .Lemmas
           .Lemma_IE_List_Length_Implies_Terminated
              (Rx_Frame (Layout.MAC_Payload_First .. Layout.Payload_IEs_Last),
               Layout.MAC_Payload_First);

         F := 1 + Natural (Header_IEs_Length);

         pragma
           Assert
             (Target (F .. F + Natural (Payload_IEs_Length) - 1)
              = Rx_Frame
                  (Layout.MAC_Payload_First .. Layout.Payload_IEs_Last));

         Frames.Info_Elements.Payloads.Lemmas.Lemma_Valid_IE_List_Preserved
           (B1 =>
              Rx_Frame (Layout.MAC_Payload_First .. Layout.Payload_IEs_Last),
            B2 => Target (F .. F + Natural (Payload_IEs_Length) - 1),
            X1 => Layout.MAC_Payload_First,
            X2 => F);

         Frames.Info_Elements.Payloads.Lemma_Nested_IE_Lists_Valid_Preserved
           (B1 =>
              Rx_Frame (Layout.MAC_Payload_First .. Layout.Payload_IEs_Last),
            B2 => Target (F .. F + Natural (Payload_IEs_Length) - 1),
            X1 => Layout.MAC_Payload_First,
            X2 => F);

         pragma
           Assert_And_Cut
             (Frames.Info_Elements.Payloads.Payload_And_Nested_IE_Lists_Valid
                (Target
                   (1 + Natural (Header_IEs_Length)
                    ..
                      Natural (Header_IEs_Length)
                      + Natural (Payload_IEs_Length))));
      end if;
   end Copy_Beacon_IEs_And_Payload;

   ------------------------------------
   -- Mark_Current_Channel_Unscanned --
   ------------------------------------

   procedure Mark_Current_Channel_Unscanned
     (Scan   : Scan_State;
      Handle : in out AdaBee.MAC.MLME.SAP.Requests.Service_Handle)
   is

      function Invariant
        (Request : SAP.MLME_Request_Type; Confirm : SAP.MLME_Confirm_Type)
         return Boolean
      is (Is_Valid (Scan, Request, Confirm))
      with Ghost, Global => (Input => Scan);

      procedure Update_SCAN_Cfm
        (Request : SAP.MLME_Request_Type;
         Confirm : in out SAP.MLME_Confirm_Type)
      with
        Inline,
        Always_Terminates => False,
        Global            => (Input => Scan),
        Pre               => Invariant (Request, Confirm),
        Post              => Invariant (Request, Confirm);

      ---------------------
      -- Update_SCAN_Cfm --
      ---------------------

      procedure Update_SCAN_Cfm
        (Request : SAP.MLME_Request_Type;
         Confirm : in out SAP.MLME_Confirm_Type)
      is
         pragma Unreferenced (Request);
      begin
         Confirm.SCAN.Unscanned_Channels (Scan.Current_Channel) := True;
      end Update_SCAN_Cfm;

      procedure Update_Confirm is new
        SAP.Requests.Update_Confirm
          (Update        => Update_SCAN_Cfm,
           Precondition  => Invariant,
           Postcondition => Invariant);

   begin
      Update_Confirm (Handle);
   end Mark_Current_Channel_Unscanned;

   --------------------------------------
   -- Schedule_Beacon_Request_Transmit --
   --------------------------------------

   procedure Schedule_Beacon_Request_Transmit is
      Beacon_Request_Frame_Length : constant :=
        Frames.MAC_Commands.Beacon_Requests.Beacon_Request_Frame_Length;

      Frame : Byte_Array (1 .. Beacon_Request_Frame_Length)
      with Relaxed_Initialization;

   begin
      AdaBee.MAC.Frames.MAC_Commands.Beacon_Requests.Build_Beacon_Request
        (Frame, PIB.DB.MAC_DSN);

      PIB.DB.MAC_DSN := PIB.DB.MAC_DSN + 1;

      AdaBee.PHY.Transmit_Delayed
        (Packet     => Frame,
         Tx_Time    => Unslotted_CSMA_CA.Next_Earliest_Transmit_Time,
         Ignore_CCA => False);

   end Schedule_Beacon_Request_Transmit;

   -----------------
   -- Cancel_Scan --
   -----------------

   procedure Cancel_Scan
     (Handle : in out AdaBee.MAC.MLME.SAP.Requests.Service_Handle)
   is
      procedure Set_Cancelled_Status
        (Request : SAP.MLME_Request_Type;
         Confirm : in out SAP.MLME_Confirm_Type)
      with
        Inline,
        Pre  => Is_Valid_SCAN_Req_And_Cfm (Request, Confirm),
        Post => SAP.Valid_Confirm (Request, Confirm)
      is
      begin
         Confirm.SCAN.Status := Cancelled;
      end Set_Cancelled_Status;

      procedure Set_Cancelled_Status is new
        SAP.Requests.Update_Confirm
          (Update        => Set_Cancelled_Status,
           Precondition  => Is_Valid_SCAN_Req_And_Cfm,
           Postcondition => SAP.Valid_Confirm);
   begin
      AdaBee.PHY.Go_Idle;

      Set_Cancelled_Status (Handle);
      SAP.Requests.Send_Confirm (Handle);
   end Cancel_Scan;

   -----------------------------------
   -- Notify_PHY_Operation_Complete --
   -----------------------------------

   procedure Notify_PHY_Operation_Complete
     (Scan   : in out Scan_State;
      Handle : in out AdaBee.MAC.MLME.SAP.Requests.Service_Handle)
   is
      use all type AdaBee.PHY.CCA_Result_Kind;

      Rx_Frame : Byte_Array (1 .. AdaBee.PHY_Constants.Max_PHY_Packet_Size)
      with Relaxed_Initialization;

      Rx_Length      : AdaBee.PHY.Packet_Length_Number;
      Rx_Metadata    : AdaBee.PHY.Receive_Metadata;
      CCA_Result     : AdaBee.PHY.CCA_Result_Kind;
      CSMA_CA_Failed : Boolean;

   begin
      case AdaBee.PHY.Current_State is

         when Rx_Complete =>
            if AdaBee.PHY.Packet_Received then

               --  Re-enable the receiver ASAP to listen for another beacon
               --  while this one is being processed.

               AdaBee.PHY.Get_Received_Packet
                 (Rx_Frame, Rx_Length, Rx_Metadata);
               AdaBee.PHY.Go_Idle;
               AdaBee.PHY.Receive_Now (Rx_End_Time => Scan.Rx_Window_End);

               if Rx_Length > 0 then
                  Process_Received_Packet
                    (Scan, Handle, Rx_Frame (1 .. Rx_Length), Rx_Metadata);
               end if;

               --  The Rx_Frame is no longer needed, so its contents can be
               --  discarded.

               pragma Unused (Rx_Frame);

            else
               --  The end of the Rx window was reached, move to the next
               --  channel.

               AdaBee.PHY.Go_Idle;

               if Scan.Current_Channel < AdaBee.PHY.RF_Channel_Number'Last then
                  Scan.Current_Channel := Scan.Current_Channel + 1;
                  Start_Scan_On_Next_Channel (Scan, Handle);
               else
                  SAP.Requests.Send_Confirm (Handle);
               end if;
            end if;

         when Tx_Complete =>

            AdaBee.PHY.Get_CCA_Result (CCA_Result);
            AdaBee.PHY.Go_Idle;

            if CCA_Result = Busy then
               Unslotted_CSMA_CA.Report_CCA_Failure (CSMA_CA_Failed);

               if CSMA_CA_Failed then

                  --  The current channel could not be scanned, so skip it and
                  --  move to the next one.

                  Mark_Current_Channel_Unscanned (Scan, Handle);

                  if Scan.Current_Channel < AdaBee.PHY.RF_Channel_Number'Last
                  then
                     Scan.Current_Channel := Scan.Current_Channel + 1;
                     Start_Scan_On_Next_Channel (Scan, Handle);
                  else
                     SAP.Requests.Send_Confirm (Handle);
                  end if;
               else

                  --  CCA reported a busy channel, but the CSMA-CA allows us
                  --  to retry sending the Beacon Request.

                  Schedule_Beacon_Request_Transmit;

               end if;

            else
               --  CCA reported a clear channel, enable the receiver to listen
               --  for beacons.

               Start_Passive_Scan_On_Current_Channel (Scan, Handle);
            end if;

         when others      =>
            pragma Assert (False); --  Unreachable

      end case;
   end Notify_PHY_Operation_Complete;

   -------------------------
   -- Initialize_SCAN_Cfm --
   -------------------------

   procedure Initialize_SCAN_Cfm
     (Request : in out AdaBee.MAC.MLME.SAP.Requests.Service_Handle)
   is
      function Postcondition
        (Request : SAP.MLME_Request_Type; Confirm : SAP.MLME_Confirm_Type)
         return Boolean
      is (Is_Valid_SCAN_Req (Request)
          and then SAP.Valid_Confirm (Request, Confirm)
          and then Confirm.SCAN.Status = No_Beacon)
      with Ghost;

      procedure Write_SCAN_Cfm
        (Request : SAP.MLME_Request_Type; Confirm : out SAP.MLME_Confirm_Type)
      with
        Inline,
        Pre  => Is_Valid_SCAN_Req (Request) and then not Confirm'Constrained,
        Post => Postcondition (Request, Confirm)
      is
      begin
         case Request.SCAN.Scan_Type is
            when Passive =>
               Confirm :=
                 (Kind => MLME_SCAN_Cfm,
                  SCAN =>
                    (Scan_Type           => Passive,
                     Status              => No_Beacon,
                     Unscanned_Channels  => [others => False],
                     PAN_Descriptor_List =>
                       [others => SAP.Default_Basic_PAN_Descriptor],
                     Nb_PAN_Descriptors  => 0));

            when Active  =>
               Confirm :=
                 (Kind => MLME_SCAN_Cfm,
                  SCAN =>
                    (Scan_Type           => Active,
                     Status              => No_Beacon,
                     Unscanned_Channels  => [others => False],
                     PAN_Descriptor_List =>
                       [others => SAP.Default_Basic_PAN_Descriptor],
                     Nb_PAN_Descriptors  => 0));

            when others  =>
               pragma Assert (False); --  Unreachable
         end case;
      end Write_SCAN_Cfm;

      procedure Write_Confirm is new
        SAP.Requests.Initialize_Confirm
          (Initialize    => Write_SCAN_Cfm,
           Precondition  => Is_Valid_SCAN_Req,
           Postcondition => Postcondition);

   begin
      Write_Confirm (Request);
   end Initialize_SCAN_Cfm;

   -----------------------------
   -- Process_Received_Packet --
   -----------------------------

   procedure Process_Received_Packet
     (Scan        : Scan_State;
      Handle      : in out AdaBee.MAC.MLME.SAP.Requests.Service_Handle;
      Rx_Frame    : in out Byte_Array;
      Rx_Metadata : AdaBee.PHY.Receive_Metadata)
   is

      function Invariant
        (Request : SAP.MLME_Request_Type; Confirm : SAP.MLME_Confirm_Type)
         return Boolean
      is (Is_Valid (Scan, Request, Confirm)
          and then Request.SCAN.Scan_Channels (Scan.Current_Channel))
      with Ghost, Global => (Input => Scan);

      function Precondition
        (Request : SAP.MLME_Request_Type; Confirm : SAP.MLME_Confirm_Type)
         return Boolean
      is (Invariant (Request, Confirm)
          and then
            Rx_Frame'Length in 1 .. AdaBee.PHY_Constants.Max_PHY_Packet_Size
          and then Rx_Frame'First = 1)
      with Ghost, Global => (Input => (Scan, Rx_Frame));

      procedure Update_SCAN_Cfm
        (Request : SAP.MLME_Request_Type;
         Confirm : in out SAP.MLME_Confirm_Type)
      with
        Inline,
        Always_Terminates => False,
        Global            =>
          (Input  => (AdaBee.MAC.MLME.PIB.DB, Scan, Rx_Metadata),
           In_Out =>
             (AdaBee.MAC.MLME.Metrics.MAC_Security_Failure,
              AdaBee.MAC.MLME.PIB.Sec_DB,
              AdaBee.MAC.MLME.SAP.Indications.Transaction_Queue,
              AdaBee.Crypto.Crypto_Engine,
              Rx_Frame)),
        Pre               => Precondition (Request, Confirm),
        Post              => Invariant (Request, Confirm);
      --  Decodes the MSDU in the Rx_Frame buffer and if it is a beacon, then
      --  either adds the beacon information to the PAN descritor list in the
      --  MLME-SCAN.confirm primitive or emits a MLME-BEACON-NOTIFY.indication
      --  primitive depending on the value of the macAutoRequest PIB attribute.

      ---------------------
      -- Update_SCAN_Cfm --
      ---------------------

      procedure Update_SCAN_Cfm
        (Request : SAP.MLME_Request_Type;
         Confirm : in out SAP.MLME_Confirm_Type)
      is
         pragma
           Annotate
             (GNATprove,
              Hide_Info,
              "Expression_Function_Body",
              SAP.Is_Valid_PAN_Descriptor);

         use all type AdaBee.MAC.Frames.Headers.IE_Present_Field;

         MHR : AdaBee.MAC.Frames.Headers.MAC_Header
         with Relaxed_Initialization;

         Frame_Layout : AdaBee.MAC.Frames.Layouts.Frame_Layout
         with Relaxed_Initialization;

         Beacon_Payload_First : Positive;
         Beacon_Payload_Last  : Natural;
         Status               : Status_Code;
         Security_Status      : Status_Code;
         Has_Payload_IEs      : Boolean;

         IE_Status_List :
           Security_Procedures.IE_Status_Array
             (1 .. AdaBee.PHY_Constants.Max_PHY_Packet_Size)
         with Relaxed_Initialization;

      begin

         pragma Assert (SAP.Is_Valid_SCAN_Cfm (Request.SCAN, Confirm.SCAN));

         AdaBee.MAC.Frames.Headers.Decoders.Decode_MHR
           (Buffer          => Rx_Frame,
            MHR             => MHR,
            Layout          => Frame_Layout,
            Has_Payload_IEs => Has_Payload_IEs,
            Result          => Status);

         if Status /= Success
           or else MHR.Frame_Type /= Beacon
           or else not MHR.Source_PAN_ID.Present
         then
            return;
         end if;

         AdaBee.MAC.MLME.Security_Procedures.Unsecure_Incoming_Frame
           (Frame               => Rx_Frame,
            MHR                 => MHR,
            Layout              => Frame_Layout,
            Payload_IEs_Present => Has_Payload_IEs,
            IE_Status_List      => IE_Status_List,
            Status              => Security_Status);

         --  IEEE 802.15.4-2024 Section 6.4.1.2 requires that all information
         --  from the frame to be unsecured shall be recorded in the PAN
         --  descriptor, even if the Status from the unsecuring process
         --  indicated an error. The content of the IE_Status_List is therefore
         --  ignored.

         pragma Unreferenced (IE_Status_List);

         --  Determine the range of the Beacon Payload (if present)

         if Security_Status /= Success then

            --  Don't report the beacon payload if the frame could not be
            --  unsecured, since it may be encrypted.

            Beacon_Payload_First := 1;
            Beacon_Payload_Last := 0;

         elsif MHR.Frame_Version = IEEE_802_15_4 then
            Beacon_Payload_First := Frame_Layout.Frame_Payload_First;
            Beacon_Payload_Last := Frame_Layout.Frame_Payload_Last;

         else
            Frames.Beacons.Get_Legacy_Beacon_Payload_Range
              (Frame_Payload        =>
                 Rx_Frame
                   (Frame_Layout.Frame_Payload_First
                    .. Frame_Layout.Frame_Payload_Last),
               Beacon_Payload_First => Beacon_Payload_First,
               Beacon_Payload_Last  => Beacon_Payload_Last);
         end if;

         if PIB.DB.MAC_Auto_Request = True
           and then MHR.IE_Present = Not_Present
           and then Beacon_Payload_Last < Beacon_Payload_First
         then

            --  When macAutoRequest is True and the beacon does not have any
            --  payload, then the PAN descriptor is stored in the
            --  MLME-SCAN.confirm primitive.
            --
            --  Ref. IEEE 802.15.4-2024 Section 6.4.1.2
            --
            --  Note that this implementation allows the max size of the PAN
            --  Descriptor List to be configured to zero, in which case the
            --  following code is disabled at compile time. This is useful to
            --  reduce memory usage in applications which always sets
            --  macAutoRequest = False, and therefore never uses the
            --  PAN descriptor list in the MLME-SCAN.confirm.

            declare
               PAN_Descriptor_List_Enabled : constant Boolean :=
                 Adabee_Mlme_Config.MLME_SCAN_Cfm_Max_PAN_Descriptors > 0;

               Increment_Amount : constant :=
                 (if PAN_Descriptor_List_Enabled then 1 else 0);
            begin
               pragma
                 Warnings
                   (GNATprove,
                    Off,
                    "statement has no effect",
                    Reason => "Conditionally compiled code");

               if PAN_Descriptor_List_Enabled then
                  pragma
                    Warnings
                      (GNATprove,
                       Off,
                       "this statement is never reached",
                       Reason => "Conditionally compiled code");

                  --  Prevent duplicate beacons in the PAN descriptor list

                  for I in 1 .. Confirm.SCAN.Nb_PAN_Descriptors loop
                     pragma
                       Loop_Invariant
                         (for all J in 1 .. I - 1 =>
                            Confirm.SCAN.PAN_Descriptor_List (J).Coord_PAN_ID
                            /= MHR.Source_PAN_ID.PAN_ID
                            or else
                              Confirm.SCAN.PAN_Descriptor_List (J)
                                .Coord_Address
                              /= MHR.Source_Address);

                     if Confirm.SCAN.PAN_Descriptor_List (I).Coord_PAN_ID
                       = MHR.Source_PAN_ID.PAN_ID
                       and then
                         Confirm.SCAN.PAN_Descriptor_List (I).Coord_Address
                         = MHR.Source_Address
                     then
                        return;
                     end if;
                  end loop;

                  --  Add the beacon to the PAN descriptor list, if there is
                  --  space for it.

                  if Confirm.SCAN.Nb_PAN_Descriptors
                    < Confirm.SCAN.PAN_Descriptor_List'Last
                  then
                     Build_Basic_PAN_Descriptor
                       (Rx_Frame             => Rx_Frame,
                        Rx_Metadata          => Rx_Metadata,
                        Rx_Channel           => Scan.Current_Channel,
                        MHR                  => MHR,
                        Layout               => Frame_Layout,
                        Security_Status      => Security_Status,
                        PAN_Descriptor       =>
                          Confirm.SCAN.PAN_Descriptor_List
                            (Confirm.SCAN.Nb_PAN_Descriptors
                             + Increment_Amount),
                        Beacon_Payload_First => Beacon_Payload_First,
                        Beacon_Payload_Last  => Beacon_Payload_Last,
                        Status               => Status);

                     if Status = Success then
                        Lemma_PAN_Descriptor_List_Append
                          (Confirm.SCAN.PAN_Descriptor_List,
                           Confirm.SCAN.Nb_PAN_Descriptors);

                        Confirm.SCAN.Nb_PAN_Descriptors :=
                          Confirm.SCAN.Nb_PAN_Descriptors + Increment_Amount;

                        Confirm.SCAN.Status := Success;

                        pragma
                          Assert
                            (SAP.Is_Valid_SCAN_Cfm
                               (Request.SCAN, Confirm.SCAN));
                     else
                        pragma
                          Assert
                            (SAP.Is_Valid_SCAN_Cfm
                               (Request.SCAN, Confirm.SCAN));
                     end if;
                  else
                     --  The PAN descriptor list is full

                     Confirm.SCAN.Status := Limit_Reached;
                  end if;
               end if;

               pragma Warnings (GNATprove, On);
            end;
         else

            --  When macAutoRequest is False or the Beacon frame has a payload,
            --  then PAN descriptor is sent in a separate
            --  MLME-BEACON-NOTIFY.indication primitive.
            --
            --  Ref. IEEE 802.15.4-2024 Section 6.4.1.2

            Confirm.SCAN.Status := Success;

            Send_Beacon_Notify_Indication
              (Rx_Frame        => Rx_Frame,
               Rx_Metadata     => Rx_Metadata,
               Rx_Channel      => Scan.Current_Channel,
               MHR             => MHR,
               Layout          => Frame_Layout,
               Security_Status => Security_Status);

         end if;

      end Update_SCAN_Cfm;

      procedure Update_Confirm is new
        SAP.Requests.Update_Confirm
          (Update        => Update_SCAN_Cfm,
           Precondition  => Precondition,
           Postcondition => Invariant);

   begin
      Update_Confirm (Handle);
   end Process_Received_Packet;

   -----------------------------------
   -- Send_Beacon_Notify_Indication --
   -----------------------------------

   procedure Send_Beacon_Notify_Indication
     (Rx_Frame        : Byte_Array;
      Rx_Metadata     : AdaBee.PHY.Receive_Metadata;
      Rx_Channel      : AdaBee.PHY.RF_Channel_Number;
      MHR             : AdaBee.MAC.Frames.Headers.Valid_MAC_Header;
      Layout          : AdaBee.MAC.Frames.Layouts.Frame_Layout;
      Security_Status : Status_Code)
   is
      use all type AdaBee.MAC.MLME.SAP.MLME_Indication_Kind;

      Indication_Write_Result : Status_Code := Malformed_Frame;

      function Valid_Beacon_Frame return Boolean
      is (Rx_Frame'Length <= AdaBee.PHY_Constants.Max_PHY_Packet_Size
          and then Frames.Headers.Decoder_Model.Is_MHR_Valid (Rx_Frame)
          and then
            Rx_Frame'Length
            >= Frames.Headers.Encoder_Model.MHR_Length_Excluding_IEs (MHR)
          and then
            Frames.Headers.Encoder_Model.MHR_Equal_Excluding_IEs
              (MHR, Rx_Frame)
          and then MHR.Frame_Type = Beacon
          and then Layout.Header_IEs_First'Initialized
          and then Layout.Header_IEs_Last'Initialized
          and then Layout.MAC_Payload_First'Initialized
          and then Layout.MAC_Payload_Last'Initialized
          and then Layout.MAC_Payload_Last_Before_MIC'Initialized
          and then
            Frames.Layouts.Formal_Model.MAC_Header_Layout_Matches_Model
              (Rx_Frame, Layout)
          and then
            Frames.Layouts.Formal_Model.MAC_Payload_Layout_Matches_Model
              (Rx_Frame, Layout)
          and then
            Frames.Layouts.Formal_Model.Layout_Header_IEs_Valid
              (Rx_Frame, Layout)
          and then
            (if Security_Status = Success
             then
               Frames.Headers.Decoder_Model.Is_Payload_IE_Valid (Rx_Frame)
               and then Layout'Initialized
               and then
                 Frames.Layouts.Formal_Model.Layout_Matches_Model
                   (Rx_Frame, Layout)
               and then
                 (if Frames.Headers.Decoder_Model.Is_Payload_IE_Present
                       (Rx_Frame)
                  then
                    Frames
                      .Info_Elements
                      .Payloads
                      .Payload_And_Nested_IE_Lists_Valid
                         (Rx_Frame
                            (Layout.MAC_Payload_First
                             .. Layout.Payload_IEs_Last)))))
      with
        Ghost,
        Global => (Input => (Rx_Frame, MHR, Layout, Security_Status));

      function Is_Valid_MLME_BEACON_NOTIFY_Indication
        (Ind : MLME.SAP.MLME_Indication_Type) return Boolean
      is (Ind.Kind = MLME_BEACON_NOTIFY_Ind
          and then
            (if Indication_Write_Result = Success
             then MLME.SAP.Is_Valid_BEACON_NOTIFY_Ind (Ind.BEACON_NOTIFY)))
      with Ghost, Global => (Input => Indication_Write_Result);

      procedure Write_Beacon_Notify_Indication
        (Ind : out MLME.SAP.MLME_Indication_Type)
      with
        Inline,
        Global                 =>
          (Input  =>
             (Rx_Frame, Rx_Metadata, Rx_Channel, MHR, Layout, Security_Status),
           Output => Indication_Write_Result),
        Relaxed_Initialization => Ind,
        Pre                    =>
          not Ind'Constrained and then Valid_Beacon_Frame,
        Post                   =>
          Ind'Initialized and then Is_Valid_MLME_BEACON_NOTIFY_Indication (Ind)
      is
      begin
         Ind :=
           (Kind          => MLME_BEACON_NOTIFY_Ind,
            BEACON_NOTIFY =>
              (PAN_Descriptor => <>, Sequence_Number => MHR.Sequence_Number));

         Build_PAN_Descriptor
           (Rx_Frame        => Rx_Frame,
            Rx_Metadata     => Rx_Metadata,
            Rx_Channel      => Rx_Channel,
            MHR             => MHR,
            Layout          => Layout,
            Security_Status => Security_Status,
            PAN_Descriptor  => Ind.BEACON_NOTIFY.PAN_Descriptor,
            Status          => Indication_Write_Result);
      end Write_Beacon_Notify_Indication;

      procedure Initialize_Indication is new
        MLME.SAP.Indications.Initialize_Indication
          (Initialize    => Write_Beacon_Notify_Indication,
           Precondition  => Valid_Beacon_Frame,
           Postcondition => Is_Valid_MLME_BEACON_NOTIFY_Indication);

      Handle  : MLME.SAP.Indications.Indication_Handle;
      Promise : MLME.SAP.Indications.Response_Promise;

   begin
      MLME.SAP.Indications.Try_Allocate_Indication (Handle);

      if not MLME.SAP.Indications.Is_Null (Handle) then
         Initialize_Indication (Handle);

         if Indication_Write_Result = Success then
            MLME.SAP.Indications.Send_Indication (Handle, Promise);
         else
            MLME.SAP.Indications.Abort_Indication (Handle);
         end if;
      end if;

      pragma Unreferenced (Handle);
      pragma Unreferenced (Promise);
   end Send_Beacon_Notify_Indication;

   -------------------------------------------
   -- Start_Passive_Scan_On_Current_Channel --
   -------------------------------------------

   procedure Start_Passive_Scan_On_Current_Channel
     (Scan   : in out Scan_State;
      Handle : AdaBee.MAC.MLME.SAP.Requests.Service_Handle)
   is
      use type AdaBee.Time_Units.Time;

      Duration : constant AdaBee.Time_Units.Time_Span :=
        AdaBee.PHY.Symbols_Duration
          (SAP.Requests.Request_Reference (Handle).all.SCAN.Scan_Duration);

      Now : AdaBee.Time_Units.Time;
   begin
      AdaBee.PHY.Read_Clock (Now);
      Scan.Rx_Window_End := Now + Duration;

      AdaBee.PHY.Set_Receive_Filters (Beacon_Scan_Rx_Filters);
      AdaBee.PHY.Set_Channel (Scan.Current_Channel);
      AdaBee.PHY.Receive_Now (Rx_End_Time => Scan.Rx_Window_End);
   end Start_Passive_Scan_On_Current_Channel;

   ------------------------------------------
   -- Start_Active_Scan_On_Current_Channel --
   ------------------------------------------

   procedure Start_Active_Scan_On_Current_Channel (Scan : Scan_State) is
   begin
      AdaBee.PHY.Set_Channel (Scan.Current_Channel);
      Unslotted_CSMA_CA.Start_CSMA_CA;
      Schedule_Beacon_Request_Transmit;
   end Start_Active_Scan_On_Current_Channel;

   --------------------------------
   -- Start_Scan_On_Next_Channel --
   --------------------------------

   procedure Start_Scan_On_Next_Channel
     (Scan   : in out Scan_State;
      Handle : in out AdaBee.MAC.MLME.SAP.Requests.Service_Handle)
   is
      Next_Channel  : AdaBee.PHY.RF_Channel_Number := 0;
      Channel_Found : Boolean := False;

   begin

      --  Find the next channel

      for Ch in Scan.Current_Channel .. AdaBee.PHY.RF_Channel_Number'Last loop
         pragma Loop_Invariant (not Channel_Found);

         if SAP.Requests.Request_Reference (Handle).all.SCAN.Scan_Channels (Ch)
         then
            if AdaBee.PHY.Channel_Supported (Ch) then
               Next_Channel := Ch;
               Channel_Found := True;
               exit;
            end if;
         end if;
      end loop;

      if not Channel_Found then
         SAP.Requests.Send_Confirm (Handle);

      else
         Scan.Current_Channel := Next_Channel;

         case Current_Scan_Type (Handle) is
            when Passive =>
               Start_Passive_Scan_On_Current_Channel (Scan, Handle);

            when Active  =>
               Start_Active_Scan_On_Current_Channel (Scan);
         end case;
      end if;
   end Start_Scan_On_Next_Channel;

   --------------------------------------
   -- Lemma_PAN_Descriptor_List_Append --
   --------------------------------------

   procedure Lemma_PAN_Descriptor_List_Append
     (PAN_Descriptor_List : SAP.Basic_PAN_Descriptor_Array;
      Nb_PAN_Descriptors  : Natural) is
   begin
      null;
   end Lemma_PAN_Descriptor_List_Append;

end AdaBee.MAC.MLME.Beacon_Scan;
