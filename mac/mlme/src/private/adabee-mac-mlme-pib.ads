--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0
--
with AdaBee.MAC.Frames.Headers;
with AdaBee.MAC.MLME.SAP.Requests;
with AdaBee.MAC.MLME.Security_Types;
with AdaBee.PHY_Constants;

with Adabee_Mlme_Config;

private with AdaBee.PHY;

--  This package stores the MAC PIB attributes and handles MLME-SET and
--  MLME-GET requests.

private package AdaBee.MAC.MLME.PIB
  with SPARK_Mode
is

   use type AdaBee.MAC.Frames.Headers.Extended_Address_Field;
   use type AdaBee.MAC.Frames.Headers.Short_Address_Field;
   use type AdaBee.MAC.MLME.Security_Types.Sec_Device_List_Index;
   use type AdaBee.PHY_Constants.Symbol_Count;
   use all type AdaBee.MAC.MLME.SAP.MLME_Request_Kind;
   use all type AdaBee.MAC.Frames.Headers.Security_Level_Field;

   ---------------
   -- PIB Types --
   ---------------

   type Key_ID_Lookup_Descriptor_Array is
     array (Security_Types.Sec_Key_ID_Lookup_List_Index range <>)
     of AdaBee.MAC.MLME.Security_Types.Key_ID_Lookup_Descriptor
   with
     Ghost_Predicate =>
       --  Plain keys are never stored in the PIB; it only holds identifiers
       --  for keys which are stored in a platform-specific crypto engine
       --  (see package AdaBee.Crypto).
       (for all K of Key_ID_Lookup_Descriptor_Array =>
          not K.Key_Item.Key.Contains_Key_Data);

   type Device_Descriptor_Array is
     array (Security_Types.Sec_Device_List_Index range <>)
     of AdaBee.MAC.MLME.Security_Types.Device_Descriptor
   with
     Ghost_Predicate =>
       (for all D of Device_Descriptor_Array =>
        --  The broadcast ext. address and invalid short address are used
        --  to mark free slots. Therefore, entries that have a non-broadcast
        --  ext. address but invalid short address (or vice versa) are not
        --  allowed.
          (D.Ext_Address = Frames.Headers.Broadcast_Extended_Address)
          = (D.Short_Address = Frames.Headers.Invalid_Short_Address)

          --  The source address field of incoming frames should never have the
          --  broadcast address, so don't allow device table entries to use it.
          and then D.Short_Address /= Frames.Headers.Broadcast_Short_Address)

       --  There are no duplicate entries with the same ext. address
       and then
         (for all I in Device_Descriptor_Array'Range =>
            (for all J in Device_Descriptor_Array'Range =>
               (if Device_Descriptor_Array (I).Ext_Address
                  = Device_Descriptor_Array (J).Ext_Address
                then I = J)));

   type Security_Level_Descriptor_Array is
     array (Security_Types.Sec_Security_Level_List_Index range <>)
     of AdaBee.MAC.MLME.Security_Types.Security_Level_Descriptor;

   type MAC_PIB_Attributes is record
      MAC_PAN_ID                 : Frames.Headers.PAN_ID_Field := 16#FFFF#;
      MAC_Short_Address          : Frames.Headers.Short_Address_Field :=
        16#FFFF#;
      MAC_DSN                    : Bits_8 := 0;
      MAC_Max_BE                 : SAP.MAC_Max_BE_Range := 5;
      MAC_Max_CSMA_Backoffs      : SAP.MAC_Max_CSMA_Backoffs_Range := 4;
      MAC_Max_Frame_Retries      : SAP.MAC_Max_Frame_Retries_Range := 3;
      MAC_Min_BE                 : SAP.MAC_Min_BE_Range := 3;
      MAC_Unit_Backoff_Period    : SAP.MAC_Unit_Backoff_Period_Range :=
        AdaBee.PHY_Constants.Turnaround_Time + AdaBee.PHY_Constants.CCA_Time;
      MAC_Rx_On_When_Idle        : Boolean := False;
      MAC_Auto_Request           : Boolean := True;
      MAC_Security_Enabled       : Boolean := False;
      MAC_Coord_Extended_Address : Frames.Headers.Extended_Address_Field := 0;
      MAC_Coord_Short_Address    : Frames.Headers.Short_Address_Field :=
        16#FFFF#;
   end record;

   type Sec_PIB_Attributes is record
      Sec_Key_ID_Lookup_List :
        Key_ID_Lookup_Descriptor_Array
          (1 .. Adabee_Mlme_Config.Sec_Key_ID_Lookup_List_Max_Length) :=
          [others => <>];

      Sec_Device_List :
        Device_Descriptor_Array
          (1 .. Adabee_Mlme_Config.Sec_Device_List_Max_Length) :=
          [others => <>];

      Sec_Security_Level_List :
        Security_Level_Descriptor_Array
          (1 .. Adabee_Mlme_Config.Sec_Security_Level_List_Max_Length) :=
          [others => <>];

      Sec_Frame_Counter :
        AdaBee.MAC.MLME.Security_Types.Frame_Counter_Number := 0;

      Sec_Auto_Request_Security_Params :
        AdaBee.MAC.MLME.Security_Types.Security_Parameter_Descriptor :=
          (Security_Level => None);

      Sec_Enhanced_Beacon_Security_Params :
        AdaBee.MAC.MLME.Security_Types.Security_Parameter_Descriptor :=
          (Security_Level => None);

      Sec_Beacon_Security_Params :
        AdaBee.MAC.MLME.Security_Types.Security_Parameter_Descriptor :=
          (Security_Level => None);
   end record;
   --  Security-related MAC PIB attributes.
   --
   --  Ref. IEEE 802.15.4-2024 Table 9-8

   ------------------
   -- PIB Instance --
   ------------------

   Default_MAC_PIB : constant MAC_PIB_Attributes := (others => <>);
   Default_Sec_PIB : constant Sec_PIB_Attributes := (others => <>);

   DB : MAC_PIB_Attributes := (others => <>)
   with Part_Of => PIB_Attributes_Data;
   --  Stores the PIB attributes data

   Sec_DB : Sec_PIB_Attributes := (others => <>)
   with Part_Of => PIB_Attributes_Data;

   function MAC_Extended_Address return Frames.Headers.Extended_Address_Field;
   --  Read the macExtendedAddress attribute

   --------------------
   -- PIB Operations --
   --------------------

   procedure Reset
   with Post => DB = Default_MAC_PIB and then Sec_DB = Default_Sec_PIB;
   --  Reset the PIB to its default values.

   procedure SET_Request (Handle : in out SAP.Requests.Service_Handle)
   with
     Always_Terminates => False,
     Pre               =>
       not SAP.Requests.Is_Null (Handle)
       and then SAP.Requests.Request_Reference (Handle).all.Kind = MLME_SET_Req
       and then SAP.Valid_Request (SAP.Requests.Request_Reference (Handle).all)
       and then not SAP.Requests.Confirm_Written (Handle),
     Post              => SAP.Requests.Is_Null (Handle);
   --  Handle a MLME-SET.request and issue the MLME-SET.confirm

   procedure GET_Request (Handle : in out SAP.Requests.Service_Handle)
   with
     Always_Terminates => False,
     Pre               =>
       not SAP.Requests.Is_Null (Handle)
       and then SAP.Requests.Request_Reference (Handle).all.Kind = MLME_GET_Req
       and then not SAP.Requests.Confirm_Written (Handle),
     Post              => SAP.Requests.Is_Null (Handle);
   --  Handle a MLME-GET.request and issue the MLME-GET.confirm

private

   --------------------------
   -- MAC_Extended_Address --
   --------------------------

   function MAC_Extended_Address return Frames.Headers.Extended_Address_Field
   is (Frames.Headers.Extended_Address_Field (AdaBee.PHY.Get_Device_ID));

end AdaBee.MAC.MLME.PIB;
