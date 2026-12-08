--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--
with AdaBee.PHY;
with AdaBee.PHY_Constants;
with AdaBee.Crypto;

with AdaBee.MAC.Frames.Headers;
with AdaBee.MAC.Frames.Beacons;
with AdaBee.MAC.Frames.Info_Elements.Headers;
with AdaBee.MAC.Frames.Info_Elements.Payloads;
with AdaBee.MAC.MLME.Security_Types;
with AdaBee.MAC.MLME.Task_Control;

with AdaBee.Time_Units;
with Adabee_Mlme_Config;

private with System;

--  This package is the root package for the Service Access Point (SAP) for the
--  MLME (MLME-SAP).
--
--  The various MLME service primitive types are defined in this package.
--
--  Request primitives can be sent to the MLME-SAP using the services provided
--  by package `AdaBee.MAC.MLME.SAP.Requests`.

package AdaBee.MAC.MLME.SAP
  with
    Elaborate_Body,
    SPARK_Mode,
    Always_Terminates,
    Abstract_State =>
      (Confirm_Monitors with
        Synchronous,
        External =>
          (Async_Writers, Effective_Reads, Async_Readers, Effective_Writes)),
    Initializes    => Confirm_Monitors
is

   use type AdaBee.MAC.Frames.Headers.PAN_ID_Field;
   use type AdaBee.MAC.Frames.Headers.Short_Address_Field;
   use type AdaBee.MAC.Frames.Headers.Extended_Address_Field;
   use type AdaBee.MAC.Frames.Headers.Key_ID_Mode_Field;
   use type AdaBee.MAC.Frames.Headers.Key_Index_Field;
   use type AdaBee.MAC.Frames.Headers.Variant_Address;
   use type AdaBee.MAC.MLME.Security_Types.Sec_Device_List_Index;
   use type AdaBee.MAC.MLME.Security_Types.Sec_Key_ID_Lookup_List_Index;
   use all type AdaBee.MAC.Frames.Headers.Address_Mode_Field;
   use all type AdaBee.MAC.Frames.Headers.Seq_Number_Suppression_Field;
   use all type AdaBee.Crypto.Algorithm_Kind;

   --------------------
   -- PAN Descriptor --
   --------------------

   --  Ref. IEEE 802.15.4-2024 Table 8-3

   type Beacon_Type_Kind is (Beacon, Enhanced_Beacon);

   Max_Beacon_Payload_Size : constant :=
     AdaBee.PHY_Constants.Max_PHY_Packet_Size
     - (AdaBee.MAC.Frames.Min_MHR_Length + AdaBee.MAC.Frames.FCS_Length);

   type PAN_Descriptor_Type is record
      Coord_PAN_ID : MAC.Frames.Headers.PAN_ID_Field := 0;
      --  The PAN ID of the coordinator as specified in the received beacon
      --  frame.

      Coord_Address : MAC.Frames.Headers.Variant_Address := (others => <>);
      --  The address of the coordinator as specified in the beacon frame.

      Channel_Number : PHY.RF_Channel_Number := 0;
      --  The RF channel number on which the beacon was received.

      Link_Quality : PHY.LQI_Number := 0;
      --  The LQI at which the network beacon was received.

      Superframe_Spec : MAC.Frames.Beacons.Superframe_Specification_Field :=
        (Beacon_Order       => 0,
         Superframe_Order   => 0,
         Final_CAP_Slot     => 0,
         BLE                => False,
         Reserved           => 0,
         PAN_Coordinator    => False,
         Association_Permit => False);
      --  The superframe specification as specified in the received beacon
      --  frame.

      Timestamp : Time_Units.Time := 0.0;
      --  The absolute time at which the beacon frame was received.

      Beacon_Type : Beacon_Type_Kind := Beacon_Type_Kind'First;
      --  Indicates whether a beacon or enhanced beacon was received.

      GTS_Permit : Boolean := False;
      --  True if the beacon is from the PAN coordinator that is accepting
      --  GTS requests.

      Security_Params :
        AdaBee.MAC.MLME.Security_Types.Security_Parameter_Descriptor :=
          (others => <>);
      --  The security parameters of the received beacon frame.

      Security_Status : Status_Code := Unsupported_Security;
      --  Success if there was no error in the security processing of the
      --  received beacon frame. Any other value indicates an error in the
      --  security processing.

      Payload : Byte_Array (1 .. Max_Beacon_Payload_Size) := [others => 0];
      --  Stores the variable-length HeaderIeList, PayloadIeList, and
      --  BeaconPayload fields

      Header_IEs_First : Bits_8 := 0;
      --  Index of the first byte in Payload of the header IE list.

      Header_IEs_Last : Bits_8 := 0;
      --  Index of the last byte in Payload of the header IE list.
      --  This is less than Header_IEs_First when the header IE list is empty.

      Payload_IEs_First : Bits_8 := 0;
      --  Index of the first byte in Payload of the payload IE list.

      Payload_IEs_Last : Bits_8 := 0;
      --  Index of the last byte in Payload of the payload IE list.
      --  This is less than Payload_IEs_First when the payload IE list is
      --  empty.

      Beacon_Payload_First : Bits_8 := 0;
      --  Index of the first byte in Payload of the Beacon Payload.

      Beacon_Payload_Last : Bits_8 := 0;
      --  Index of the last byte in Payload of the Beacon Payload.
      --  This is less than Beacon_Payload_First when the Beacon Payload is
      --  empty.

      --  Extra info, not defined in IEEE 802.15.4-2024

      RSSI : PHY.RF_Power_dBm := 0;
      --  The received signal strength of the received beacon.
   end record;

   function Is_Valid_PAN_Descriptor (Desc : PAN_Descriptor_Type) return Boolean
   is (
       --  If header IEs are present, then the slice of Payload in the range
       --  Header_IEs_First .. Header_IEs_Last contains a valid header IE list.
       (if Desc.Header_IEs_First <= Desc.Header_IEs_Last
        then
          Natural (Desc.Header_IEs_First) in Desc.Payload'Range
          and then Natural (Desc.Header_IEs_Last) in Desc.Payload'Range
          and then
            Frames.Info_Elements.Headers.Lists.Formal_Model.Valid_IE_List
              (Desc.Payload
                 (Natural (Desc.Header_IEs_First)
                  .. Natural (Desc.Header_IEs_Last))))

       --  If payload IEs are present, then the slice of Payload in the range
       --  Payload_IEs_First .. Payload_IEs_Last contains a valid payload IE
       --  list.
       and then
         (if Desc.Payload_IEs_First <= Desc.Payload_IEs_Last
          then
            Natural (Desc.Payload_IEs_First) in Desc.Payload'Range
            and then Natural (Desc.Payload_IEs_Last) in Desc.Payload'Range
            and then
              Frames.Info_Elements.Payloads.Payload_And_Nested_IE_Lists_Valid
                (Desc.Payload
                   (Natural (Desc.Payload_IEs_First)
                    .. Natural (Desc.Payload_IEs_Last))))

       --  Beacon_Payload_First .. Beacon_Payload_Last is a valid slice of
       --  the Payload buffer.
       and then
         (if Desc.Beacon_Payload_First <= Desc.Beacon_Payload_Last
          then
            Natural (Desc.Beacon_Payload_First) in Desc.Payload'Range
            and then Natural (Desc.Beacon_Payload_Last) in Desc.Payload'Range))
   with Ghost;

   -----------------------
   -- MLME-SCAN.request --
   -----------------------

   --  Ref. IEEE 802.15.4-2024 Section 8.2.8.2

   type Scan_Type_Kind is (ED, Active, Passive, Orphan, Enhanced_Active);
   --  MLME-SCAN.request ScanType field
   --
   --  RIT_PASSIVE scan is not supported.

   type MLME_SCAN_Req_Type (Scan_Type : Scan_Type_Kind := ED) is record
      Scan_Channels : PHY.Channel_Boolean_Array := [others => False];
      --  List of channels to be scanned.
      --
      --  For each channel index in the array, True indicates that the channel
      --  is to be scanned, and False indicates that the channel is not
      --  scanned.

      Scan_Duration : PHY_Constants.Symbol_Count := 0;
      --  The length of time, in symbol periods, to spend scanning each
      --  channel.
      --
      --  This is ignored for orphan scans.

      case Scan_Type is
         when Enhanced_Active =>
            PAN_ID_Suppressed : Boolean := False;
            --  Set to True if the PAN ID is suppressed in the Enhanced Beacon
            --  Request frame, or False otherwise.

            Seq_Num_Suppressed : Boolean := False;
            --  Set to True if the sequence number is suppressed in the
            --  Enhanced Beacon Request frame, or False otherwise.

         when ED | Active | Passive | Orphan =>
            null;
      end case;
   end record;

   -----------------------
   -- MLME-SCAN.confirm --
   -----------------------

   --  Ref. IEEE 802.15.4-2024 Section 8.2.8.3

   type Channel_ED_Range_Array is array (PHY.RF_Channel_Number) of PHY.ED_Range
   with Pack;
   --  Energy Detection measurement for each RF channel

   subtype MLME_SCAN_Cfm_PAN_Descriptors_Length is
     Natural range 0 .. Adabee_Mlme_Config.MLME_SCAN_Cfm_Max_PAN_Descriptors;
   --  Represents the number of PAN Descriptors in the PanDescriptorList field
   --  of a MLME-SCAN.confirm primitive.

   type MLME_SCAN_Cfm_PAN_Descriptors is
     array (Positive range <>) of PAN_Descriptor_Type;
   --  Array of PAN Descriptors

   type MLME_SCAN_Cfm_Type (Scan_Type : Scan_Type_Kind := ED) is record
      Status : Status_Code := Transaction_Expired;
      --  The status of the scan request

      case Scan_Type is
         when ED =>
            Energy_Detect_List : Channel_ED_Range_Array := [others => 0];
            --  The list of energy measurements, one for each channel searched.
            --
            --  Measurements are valid only if a scan was requested on the
            --  channel and Status is Success.

         when others =>
            Unscanned_Channels : PHY.Channel_Boolean_Array :=
              [others => False];
            --  List of channels given in the request that were not scanned

            case Scan_Type is

               when Active | Passive | Enhanced_Active =>
                  PAN_Descriptor_List :
                    MLME_SCAN_Cfm_PAN_Descriptors
                      (1 .. MLME_SCAN_Cfm_PAN_Descriptors_Length'Last) :=
                      [others => <>];
                  --  List of PAN descriptors, one for each beacon found during
                  --  the scan if macAutoRequest is set to True.

                  Nb_PAN_Descriptors : MLME_SCAN_Cfm_PAN_Descriptors_Length :=
                    0;
                  --  The number of PAN Descriptors stored in
                  --  PAN_Descriptor_List.

               when others =>
                  null;
            end case;
      end case;
   end record;

   function Is_Valid_SCAN_Cfm
     (Request : MLME_SCAN_Req_Type; Confirm : MLME_SCAN_Cfm_Type)
      return Boolean
   is (Confirm.Scan_Type = Request.Scan_Type

       --  IEEE 802.15.4-2024 Table 8-19 describes UnscannedChannels as:
       --  "A list of the channels given in the request that were not scanned."
       --
       --  So we only allow elements in Unscanned_Channels to be True if they
       --  are one of the channels given in the request.
       and then
         (if Confirm.Scan_Type /= ED
          then
            (for all Ch in PHY.RF_Channel_Number =>
               (if Confirm.Unscanned_Channels (Ch)
                then Request.Scan_Channels (Ch)))));

   ----------------------
   -- MLME-SET.request --
   ----------------------

   --  Ref. IEEE 802.15.4-2024 Section 8.2.5.4

   type PIB_Attribute_Kind is
     (MAC_Auto_Request,
      MAC_DSN,
      MAC_Extended_Address,
      MAC_Max_BE,
      MAC_Max_CSMA_Backoffs,
      MAC_Max_Frame_Retries,
      MAC_Min_BE,
      MAC_PAN_ID,
      MAC_Rx_On_When_Idle,
      MAC_Security_Enabled,
      MAC_Short_Address,
      MAC_Coord_Extended_Address,
      MAC_Coord_Short_Address,

      --  Security-related MAC PIB attributes
      Sec_Key_ID_Lookup_List,
      Sec_Device_List,
      Sec_Security_Level_List,
      Sec_Frame_Counter,
      Sec_Auto_Request_Security_Params,
      Sec_Enhanced_Beacon_Security_Params,
      Sec_Beacon_Security_Params,

      --  PHY PIB attributes
      PHY_CCA_Mode);
   --  Set of supported MAC PIB attributes

   subtype Read_Only_PIB_Attributes is PIB_Attribute_Kind
   with Static_Predicate => Read_Only_PIB_Attributes in MAC_Extended_Address;
   --  Set of MAC PIB attributes that are read-only

   subtype Writable_PIB_Attributes is PIB_Attribute_Kind
   with
     Static_Predicate =>
       Writable_PIB_Attributes not in Read_Only_PIB_Attributes;

   subtype MAC_Min_BE_Range is Natural range 0 .. 8;
   subtype MAC_Max_BE_Range is Natural range 3 .. 8;
   subtype MAC_Max_CSMA_Backoffs_Range is Natural range 0 .. 5;
   subtype MAC_Max_Frame_Retries_Range is Natural range 0 .. 7;

   type List_Operation_Kind is (Insert, Remove);

   type Device_Lookup_Method_Kind is
     (By_Index, By_Short_Address, By_Extended_Address);

   type Sec_Device_List_Entry_ID
     (Lookup_Method : Device_Lookup_Method_Kind := By_Index)
   is record
      case Lookup_Method is
         when By_Index =>
            Device_Index : Security_Types.Sec_Device_List_Index := 1;
            --  The index of the element in the secDeviceList

         when By_Short_Address =>
            Device_Short_Address : Frames.Headers.Short_Address_Field := 0;
            --  The short address of the device descriptor in the secDeviceList

         when By_Extended_Address =>
            Device_Extended_Address : Frames.Headers.Extended_Address_Field :=
              0;
            --  The extended address of the device descriptor in the
            --  secDeviceList.
      end case;
   end record;
   --  Information to identify a device descriptor entry in the secDeviceList
   --  PIB attribute.
   --
   --  A device descriptor can be identified by its index in the list, or
   --  by its short or extended address.

   type Sec_Device_List_Operation
     (Operation : List_Operation_Kind := Insert)
   is record
      case Operation is
         when Insert =>
            Descriptor : Security_Types.Device_Descriptor := (others => <>);
            --  The device descriptor to add to the device list

            Allow_Overwrite : Boolean := False;
            --  When True, if an existing device descriptor entry is found with
            --  the same extended address, then that entry is overwritten.
            --
            --  When False, if an existing device descriptor entry is found
            --  with the same extended address, then Invalid_Parameter is
            --  returned and the device list is not modified.

         when Remove =>
            Descriptor_ID : Sec_Device_List_Entry_ID := (others => <>);
            --  Identifies the descriptor to be removed
      end case;
   end record;
   --  Describes an operation to perform on the secDeviceList PIB attribute.

   type Key_Lookup_Method_Kind is (By_Index, By_Key_ID, By_Device_Address);

   type Sec_Key_ID_Lookup_ID
     (Lookup_Method : Key_Lookup_Method_Kind := By_Index)
   is record
      case Lookup_Method is
         when By_Index =>
            Key_Index : Security_Types.Sec_Key_ID_Lookup_List_Index :=
              Security_Types.Sec_Key_ID_Lookup_List_Index'First;

         when By_Key_ID =>
            Key_ID : Frames.Headers.Variant_Key_ID := (others => <>);

         when By_Device_Address =>
            Key_Device_PAN_ID : AdaBee.MAC.Frames.Headers.PAN_ID_Field := 0;

            Key_Device_Addr : AdaBee.MAC.Frames.Headers.Variant_Address :=
              (others => <>);
      end case;
   end record;

   type Sec_Key_ID_Lookup_List_Operation
     (Operation : List_Operation_Kind := Insert)
   is record
      case Operation is
         when Insert =>
            Descriptor : Security_Types.Key_ID_Lookup_Descriptor :=
              (others => <>);
            --  The key ID lookup descriptor to add to the PIB.

            Allow_Overwrite : Boolean := False;
            --  When True, if an existing key ID lookup descriptor is found
            --  with the same key ID, then that entry is overwritten.
            --
            --  When False, if an existing device descriptor entry is found
            --  with the same key ID, then Invalid_Parameter is returned and
            --  the key ID lookup list is not modified.

         when Remove =>
            Descriptor_ID : Sec_Key_ID_Lookup_ID := (others => <>);
      end case;
   end record;

   type MLME_SET_Req_Type
     (PIB_Attribute : Writable_PIB_Attributes := MAC_Auto_Request)
   is record
      case PIB_Attribute is
         when MAC_Auto_Request =>
            Auto_Request : Boolean := False;

         when MAC_DSN =>
            DSN : Bits_8 := 0;

         when MAC_Min_BE =>
            Min_BE : MAC_Min_BE_Range := MAC_Min_BE_Range'First;

         when MAC_Max_BE =>
            Max_BE : MAC_Max_BE_Range := MAC_Max_BE_Range'First;

         when MAC_Max_CSMA_Backoffs =>
            Max_CSMA_Backoffs : MAC_Max_CSMA_Backoffs_Range := 0;

         when MAC_Short_Address | MAC_Coord_Short_Address =>
            Short_Address : Frames.Headers.Short_Address_Field := 0;

         when MAC_Coord_Extended_Address =>
            Extended_Address : Frames.Headers.Extended_Address_Field := 0;

         when MAC_Max_Frame_Retries =>
            Max_Frame_Retries : MAC_Max_Frame_Retries_Range := 0;

         when MAC_PAN_ID =>
            PAN_ID : Frames.Headers.PAN_ID_Field := 0;

         when MAC_Rx_On_When_Idle =>
            Rx_On_When_Idle : Boolean := False;

         when MAC_Security_Enabled =>
            Security_Enabled : Boolean := False;

         when PHY_CCA_Mode =>
            CCA_Mode : AdaBee.PHY.CCA_Mode_Kind := AdaBee.PHY.ALOHA;

         when Sec_Key_ID_Lookup_List =>
            Key_ID_Lookup_List_Op : Sec_Key_ID_Lookup_List_Operation :=
              (others => <>);

         when Sec_Device_List =>
            Device_List_Op : Sec_Device_List_Operation := (others => <>);

         when Sec_Security_Level_List =>
            Security_Level_Index :
              Security_Types.Sec_Security_Level_List_Index :=
                Security_Types.Sec_Security_Level_List_Index'First;

            Security_Level_Descriptor :
              AdaBee.MAC.MLME.Security_Types.Security_Level_Descriptor :=
                (others => <>);

         when Sec_Frame_Counter =>
            Frame_Counter :
              AdaBee.MAC.MLME.Security_Types.Frame_Counter_Number := 0;

         when Sec_Auto_Request_Security_Params
            | Sec_Enhanced_Beacon_Security_Params
            | Sec_Beacon_Security_Params
         =>
            Security_Params :
              AdaBee.MAC.MLME.Security_Types.Security_Parameter_Descriptor :=
                (others => <>);
      end case;
   end record;

   function Is_Valid_SET_Req (Request : MLME_SET_Req_Type) return Boolean
   is (case Request.PIB_Attribute is
         when Sec_Device_List        =>
           (case Request.Device_List_Op.Operation is
              when Insert =>
                --  The device extended address cannot be the broadcast address
                Request
                  .Device_List_Op
                  .Descriptor
                  .Ext_Address
                /= Frames.Headers.Broadcast_Extended_Address

                --  The device short address cannot be an invalid address or
                --  the broadcast address
                and then
                  Request.Device_List_Op.Descriptor.Short_Address
                  not in Frames.Headers.Invalid_Short_Address
                       | Frames.Headers.Broadcast_Short_Address,

              when Remove => True),

         when Sec_Key_ID_Lookup_List =>
           (case Request.Key_ID_Lookup_List_Op.Operation is
              when Insert =>
                --  For mode 0 keys, a non-empty device address must be given
                (if Request.Key_ID_Lookup_List_Op.Descriptor.Key_ID_Mode = 0
                 then
                   Request
                     .Key_ID_Lookup_List_Op
                     .Descriptor
                     .Key_Device_Addr
                     .Mode
                   in Short | Extended),

              when Remove => True),

         when others                 => True);

   ----------------------
   -- MLME-SET.confirm --
   ----------------------

   --  Ref. IEEE 802.15.4-2024 Section 8.2.5.5

   type MLME_SET_Cfm_Type is record
      PIB_Attribute : PIB_Attribute_Kind := PIB_Attribute_Kind'First;
      Status        : Status_Code := Transaction_Expired;
   end record;

   function Is_Valid_SET_Cfm
     (Request : MLME_SET_Req_Type; Confirm : MLME_SET_Cfm_Type) return Boolean
   is (Confirm.PIB_Attribute = Request.PIB_Attribute);

   ----------------------
   -- MLME-GET.request --
   ----------------------

   --  Ref. IEEE 802.15.4-2024 Section 8.2.5.2

   type MLME_GET_Req_Type
     (PIB_Attribute : PIB_Attribute_Kind := PIB_Attribute_Kind'First)
   is record
      case PIB_Attribute is
         when Sec_Key_ID_Lookup_List =>
            Key_Lookup_ID : Sec_Key_ID_Lookup_ID := (others => <>);

         when Sec_Device_List =>
            Device_ID : Sec_Device_List_Entry_ID := (others => <>);

         when Sec_Security_Level_List =>
            Security_Level_Index :
              Security_Types.Sec_Security_Level_List_Index :=
                Security_Types.Sec_Security_Level_List_Index'First;

         when others =>
            null;
      end case;
   end record;

   ----------------------
   -- MLME-GET.confirm --
   ----------------------

   --  Ref. IEEE 802.15.4-2024 Section 8.2.5.2

   type MLME_GET_Cfm_Type
     (PIB_Attribute : PIB_Attribute_Kind := PIB_Attribute_Kind'First;
      Status        : Status_Code := Status_Code'First)
   is record
      --  The attribute value is only present when Status = Success

      case Status is
         when Success =>
            case PIB_Attribute is
               when MAC_Auto_Request =>
                  Auto_Request : Boolean := False;

               when MAC_DSN =>
                  DSN : Bits_8 := 0;

               when MAC_Min_BE =>
                  Min_BE : MAC_Min_BE_Range := MAC_Min_BE_Range'First;

               when MAC_Max_BE =>
                  Max_BE : MAC_Max_BE_Range := MAC_Max_BE_Range'First;

               when MAC_Max_CSMA_Backoffs =>
                  Max_CSMA_Backoffs : MAC_Max_CSMA_Backoffs_Range := 0;

               when MAC_Short_Address | MAC_Coord_Short_Address =>
                  Short_Address : Frames.Headers.Short_Address_Field := 0;

               when MAC_Extended_Address | MAC_Coord_Extended_Address =>
                  Extended_Address : Frames.Headers.Extended_Address_Field :=
                    0;

               when MAC_Max_Frame_Retries =>
                  Max_Frame_Retries : MAC_Max_Frame_Retries_Range := 0;

               when MAC_PAN_ID =>
                  PAN_ID : Frames.Headers.PAN_ID_Field := 0;

               when MAC_Rx_On_When_Idle =>
                  Rx_On_When_Idle : Boolean := False;

               when MAC_Security_Enabled =>
                  Security_Enabled : Boolean := False;

               when PHY_CCA_Mode =>
                  CCA_Mode : AdaBee.PHY.CCA_Mode_Kind := AdaBee.PHY.ALOHA;

               when Sec_Key_ID_Lookup_List =>
                  Key_Descriptor :
                    AdaBee.MAC.MLME.Security_Types.Key_ID_Lookup_Descriptor :=
                      (others => <>);

                  Key_Index : Security_Types.Sec_Key_ID_Lookup_List_Index :=
                    Security_Types.Sec_Key_ID_Lookup_List_Index'First;

               when Sec_Device_List =>
                  Device_Descriptor :
                    AdaBee.MAC.MLME.Security_Types.Device_Descriptor :=
                      (others => <>);

                  Device_Index : Security_Types.Sec_Device_List_Index :=
                    Security_Types.Sec_Device_List_Index'First;

               when Sec_Security_Level_List =>
                  Security_Level_Descriptor :
                    AdaBee.MAC.MLME.Security_Types.Security_Level_Descriptor :=
                      (others => <>);

               when Sec_Frame_Counter =>
                  Frame_Counter :
                    AdaBee.MAC.MLME.Security_Types.Frame_Counter_Number := 0;

               when Sec_Auto_Request_Security_Params
                  | Sec_Enhanced_Beacon_Security_Params
                  | Sec_Beacon_Security_Params
               =>
                  Security_Params :
                    AdaBee
                      .MAC
                      .MLME
                      .Security_Types
                      .Security_Parameter_Descriptor := (others => <>);
            end case;

         when others =>
            null;
      end case;
   end record
   with
     Predicate =>
       --  The raw key is never returned by the MLME
       (if Status = Success and then PIB_Attribute = Sec_Key_ID_Lookup_List
        then not Key_Descriptor.Key_Item.Key.Contains_Key_Data);

   function Is_Valid_GET_Cfm
     (Request : MLME_GET_Req_Type; Confirm : MLME_GET_Cfm_Type) return Boolean
   is (Confirm.PIB_Attribute = Request.PIB_Attribute
       and then
         (if Confirm.PIB_Attribute = Sec_Device_List
            and then Confirm.Status = Success
          then
            (case Request.Device_ID.Lookup_Method is
               when By_Index            =>
                 Confirm.Device_Index = Request.Device_ID.Device_Index,

               when By_Short_Address    =>
                 Confirm.Device_Descriptor.Short_Address
                 = Request.Device_ID.Device_Short_Address,

               when By_Extended_Address =>
                 Confirm.Device_Descriptor.Ext_Address
                 = Request.Device_ID.Device_Extended_Address)

          elsif Confirm.PIB_Attribute = Sec_Key_ID_Lookup_List
            and then Confirm.Status = Success
          then
            (case Request.Key_Lookup_ID.Lookup_Method is
               when By_Index          =>
                 Confirm.Key_Index = Request.Key_Lookup_ID.Key_Index,

               when By_Key_ID         =>
                 Confirm.Key_Descriptor.Key_ID_Mode
                 = Request.Key_Lookup_ID.Key_ID.Mode

                 and then
                   (case Request.Key_Lookup_ID.Key_ID.Mode is
                      when 0 => True,

                      when 1 =>
                        Confirm.Key_Descriptor.Key_Index
                        = Request.Key_Lookup_ID.Key_ID.Key_Index,

                      when 2 =>
                        Confirm.Key_Descriptor.Key_Index
                        = Request.Key_Lookup_ID.Key_ID.Key_Index

                        and then
                          Confirm.Key_Descriptor.Key_Source_4
                          = Request.Key_Lookup_ID.Key_ID.Key_Source_4,

                      when 3 =>
                        Confirm.Key_Descriptor.Key_Index
                        = Request.Key_Lookup_ID.Key_ID.Key_Index

                        and then
                          Confirm.Key_Descriptor.Key_Source_8
                          = Request.Key_Lookup_ID.Key_ID.Key_Source_8),

               when By_Device_Address =>
                 Confirm.Key_Descriptor.Key_ID_Mode = 0
                 and then
                   Confirm.Key_Descriptor.Key_Device_PAN_ID
                   = Request.Key_Lookup_ID.Key_Device_PAN_ID
                 and then
                   Confirm.Key_Descriptor.Key_Device_Addr
                   = Request.Key_Lookup_ID.Key_Device_Addr)

          else True));

   ------------------------
   -- MLME-RESET.request --
   ------------------------

   --  Ref. IEEE 802.15.4-2024 Section 8.2.6.2

   type MLME_RESET_Req_Type is record
      Set_Default_PIB : Boolean := True;
      --  If True, the MAC sublayer is reset and all MAC PIB attributes are
      --  set to their default values. If False, the MAC sublayer is reset, but
      --  all MAC PIB attributes retain their values from before the reset.
   end record;

   ------------------------
   -- MLME-RESET.confirm --
   ------------------------

   --  Ref. IEEE 802.15.4-2024 Section 8.2.6.3

   --  Success is the only allowed result, as specified in Table 8-13 of
   --  IEEE 802.15.4-2024.

   type MLME_RESET_Cfm_Type is record
      Status : Status_Code := Success;
   end record
   with Predicate => Status = Success;

   -------------------
   -- MLME Requests --
   -------------------

   type MLME_Request_Kind is
     (MLME_SCAN_Req, MLME_SET_Req, MLME_GET_Req, MLME_RESET_Req);

   type MLME_Request_Type
     (Kind : MLME_Request_Kind := MLME_Request_Kind'First)
   is record
      case Kind is
         when MLME_SCAN_Req =>
            SCAN : MLME_SCAN_Req_Type := (others => <>);

         when MLME_SET_Req =>
            SET : MLME_SET_Req_Type := (others => <>);

         when MLME_GET_Req =>
            GET : MLME_GET_Req_Type := (others => <>);

         when MLME_RESET_Req =>
            RESET : MLME_RESET_Req_Type := (others => <>);
      end case;
   end record;

   function Requires_Confirm (Request : MLME_Request_Type) return Boolean
   is (case Request.Kind is
         when MLME_SCAN_Req  => True,
         when MLME_SET_Req   => True,
         when MLME_GET_Req   => True,
         when MLME_RESET_Req => True);

   function Request_Requires_Cleanup
     (Request : MLME_Request_Type) return Boolean
   is (

       --  If an MLME-SET.request contains a raw key, then the key needs to be
       --  sanitized from memory (i.e. set to all zeroes) before the
       --  transaction is completed.
       Request.Kind = MLME_SET_Req
       and then Request.SET.PIB_Attribute = Sec_Key_ID_Lookup_List
       and then Request.SET.Key_ID_Lookup_List_Op.Operation = Insert
       and then
         (declare
            Key_Desc : Security_Types.Key_Descriptor renames
              Request.SET.Key_ID_Lookup_List_Op.Descriptor.Key_Item;
          begin
            Key_Desc.Key.Contains_Key_Data
            and then
              (case Key_Desc.Key.AEAD_Algorithm is
                 when AES_128_CCM_Star | AES_128_CCM =>
                   not Is_All_Zeroes (Key_Desc.Key.Key_128),
                 when AES_256_CCM                    =>
                   not Is_All_Zeroes (Key_Desc.Key.Key_256))));

   function Valid_Request (Request : MLME_Request_Type) return Boolean
   is (case Request.Kind is
         when MLME_SET_Req => Is_Valid_SET_Req (Request.SET),
         when others       => True);

   ------------------------
   -- MLME Confirmations --
   ------------------------

   type MLME_Confirm_Kind is
     (MLME_SCAN_Cfm, MLME_SET_Cfm, MLME_GET_Cfm, MLME_RESET_Cfm);

   type MLME_Confirm_Type
     (Kind : MLME_Confirm_Kind := MLME_Confirm_Kind'First)
   is record
      case Kind is
         when MLME_SCAN_Cfm =>
            SCAN : MLME_SCAN_Cfm_Type := (others => <>);

         when MLME_SET_Cfm =>
            SET : MLME_SET_Cfm_Type := (others => <>);

         when MLME_GET_Cfm =>
            GET : MLME_GET_Cfm_Type := (others => <>);

         when MLME_RESET_Cfm =>
            RESET : MLME_RESET_Cfm_Type := (others => <>);
      end case;
   end record;

   function Confirm_Requires_Cleanup
     (Confirm : MLME_Confirm_Type with Unreferenced) return Boolean
   is (False);

   function Valid_Confirm
     (Request : MLME_Request_Type; Confirm : MLME_Confirm_Type) return Boolean
   is (case Request.Kind is
         when MLME_SCAN_Req  =>
           Confirm.Kind = MLME_SCAN_Cfm
           and then Is_Valid_SCAN_Cfm (Request.SCAN, Confirm.SCAN),

         when MLME_SET_Req   =>
           Confirm.Kind = MLME_SET_Cfm
           and then Is_Valid_SET_Cfm (Request.SET, Confirm.SET),

         when MLME_GET_Req   =>
           Confirm.Kind = MLME_GET_Cfm
           and then Is_Valid_GET_Cfm (Request.GET, Confirm.GET),

         when MLME_RESET_Req => Confirm.Kind = MLME_RESET_Cfm);

   -------------------------
   --  MLME Request Kinds --
   -------------------------

   --  LibSAP allows proving that the kind of request is preserved throughout
   --  the transaction lifecycle.
   --
   --  This is useful for the user to be able to prove that the key aspects of
   --  the original request have not been changed when they get the confirm
   --  primitive back. For example, if they sent a MLME-SCAN.request, then they
   --  will get a MLME-SCAN.request back (and not say, a MLME-SET.request).
   --
   --  For some kinds of requests it is also desirable to prove that some key
   --  fields of the request are also preserved. For example, in the case of
   --  the MLME-SCAN.request it is useful to prove that the Scan_Type field
   --  is also preserved.
   --
   --  MLME_Compound_Request_Kind is defined for this purpose. This type
   --  should be as small as reasonably practicable since it is copied in a
   --  few places within LibSAP. This may change in the future when ghost
   --  fields are supported in GNATprove.

   type MLME_Compound_Request_Kind
     (Kind : MLME_Request_Kind := MLME_Request_Kind'First)
   is record
      case Kind is
         when MLME_SCAN_Req =>
            Scan_Type : Scan_Type_Kind := Scan_Type_Kind'First;

         when MLME_GET_Req | MLME_SET_Req =>
            PIB_Attribute : PIB_Attribute_Kind := PIB_Attribute_Kind'First;

         when others =>
            null;
      end case;
   end record
   with Size => 16;

   function Request_Kind
     (Request : MLME_Request_Type) return MLME_Compound_Request_Kind
   is (case Request.Kind is
         when MLME_SCAN_Req  =>
           (Kind => MLME_SCAN_Req, Scan_Type => Request.SCAN.Scan_Type),

         when MLME_SET_Req   =>
           (Kind => MLME_SET_Req, PIB_Attribute => Request.SET.PIB_Attribute),

         when MLME_GET_Req   =>
           (Kind => MLME_GET_Req, PIB_Attribute => Request.GET.PIB_Attribute),

         when MLME_RESET_Req => (Kind => MLME_RESET_Req))
   with Post => Request_Kind'Result.Kind = Request.Kind;

   function Request_Kind_Requires_Cleanup
     (Kind : MLME_Compound_Request_Kind) return Boolean
   is (
       --  MLME-SET requests that write the secKeyIdLookupList attribute might
       --  need sanitizing (in the case where it contains a plaintext
       --  encryption key).
       Kind.Kind = MLME_SET_Req
       and then Kind.PIB_Attribute = Sec_Key_ID_Lookup_List);

   -----------------------------------
   -- MLME-BEACON-NOTIFY.indication --
   -----------------------------------

   type MLME_BEACON_NOTIFY_Ind_Type is record
      PAN_Descriptor  : PAN_Descriptor_Type := (others => <>);
      Sequence_Number : AdaBee.MAC.Frames.Headers.Variant_Sequence_Number :=
        (Suppression => Suppressed);
   end record;

   function Is_Valid_BEACON_NOTIFY_Ind
     (Ind : MLME_BEACON_NOTIFY_Ind_Type) return Boolean
   is (
       --  The sequence number is always present in beacon frames.
       --  Enhanced beacon frames can have their sequence number suppressed.
       if Ind.PAN_Descriptor.Beacon_Type = Beacon
       then Ind.Sequence_Number.Suppression = Not_Suppressed);

   ----------------------
   -- MLME Indications --
   ----------------------

   type MLME_Indication_Kind is (MLME_BEACON_NOTIFY_Ind)
   with Default_Value => MLME_BEACON_NOTIFY_Ind;

   type MLME_Indication_Type
     (Kind : MLME_Indication_Kind := MLME_Indication_Kind'First)
   is record
      case Kind is
         when MLME_BEACON_NOTIFY_Ind =>
            BEACON_NOTIFY : MLME_BEACON_NOTIFY_Ind_Type := (others => <>);
      end case;
   end record;

   function Valid_Indication (Ind : MLME_Indication_Type) return Boolean
   is (case Ind.Kind is
         when MLME_BEACON_NOTIFY_Ind =>
           Is_Valid_BEACON_NOTIFY_Ind (Ind.BEACON_NOTIFY));

   function Requires_Response
     (Ind : MLME_Indication_Type with Unreferenced) return Boolean
   is (False);

   function Indication_Requires_Cleanup
     (Ind : MLME_Indication_Type with Unreferenced) return Boolean
   is (False);

   --------------------
   -- MLME Responses --
   --------------------

   type MLME_Response_Type is record
      Dummy : Bits_8 := 0;
   end record;

   function Valid_Response
     (Ind : MLME_Indication_Type with Unreferenced;
      Res : MLME_Response_Type with Unreferenced) return Boolean
   is (True);

   function Response_Requires_Cleanup
     (Res : MLME_Response_Type with Unreferenced) return Boolean
   is (False);

   ---------------------------
   -- MLME Indication Kinds --
   ---------------------------

   function Indication_Kind
     (Ind : MLME_Indication_Type) return MLME_Indication_Kind
   is (Ind.Kind);

   function Indication_Kind_Requires_Cleanup
     (Kind : MLME_Indication_Kind with Unreferenced) return Boolean
   is (False);

   ----------------------------
   -- Transaction Management --
   ----------------------------

   subtype Transaction_ID_Range is
     Positive range 1 .. Adabee_Mlme_Config.MLME_Request_Queue_Capacity;

   procedure Notify_Confirm_Pending (TID : Transaction_ID_Range)
   with
     Global =>
       (In_Out => (Confirm_Monitors, AdaBee.MAC.MLME.Task_Control.MAC_Events));
   --  Called when a confirmation primitive is sent via the MLME-SAP.
   --
   --  This signals the relevant protected object(s) to wake up the next
   --  higher layer(s).

   procedure Notify_Response_Pending (TID : Positive)
   with Inline, Global => (In_Out => AdaBee.PHY.Radio_Events);
   --  Notify the MLME task that a .response primitive has been sent via the
   --  MLME-SAP.

private

   protected type Monitor with Priority => System.Priority'Last is
      entry Wait;
      procedure Notify;
      procedure Clear;
   private
      Signalled : Boolean := False;
   end Monitor;

   type Monitor_Array is array (Transaction_ID_Range) of Monitor;

   Monitors : Monitor_Array
   with Part_Of => Confirm_Monitors;

end AdaBee.MAC.MLME.SAP;
