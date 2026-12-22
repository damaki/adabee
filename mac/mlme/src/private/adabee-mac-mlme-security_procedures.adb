--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0
--

with AdaBee.MAC.Frames.Payloads;
with AdaBee.MAC.MLME.Security_Procedures.IE_Procedures;
with AdaBee.MAC.MLME.Security_Procedures.AEAD_Transforms;

package body AdaBee.MAC.MLME.Security_Procedures
  with SPARK_Mode
is
   use type AdaBee.MAC.Frames.Headers.PAN_ID_Field;

   use all type AdaBee.MAC.Frames.Headers.Security_Level_Field;

   procedure Lookup_MAC_Command
     (Frame       : Byte_Array;
      Layout      : AdaBee.MAC.Frames.Layouts.Frame_Layout;
      Status      : out Status_Code;
      MAC_Command : out Bits_8)
   with
     Global => null,
     Pre    =>
       Frames.Headers.Decoder_Model.Is_MHR_Valid (Frame)
       and then
         Frames.Headers.Decoder_Model.Get_Frame_Type (Frame)
         = Frames.Headers.MAC_Command
       and then Frames.Headers.Decoder_Model.Is_Payload_IE_Valid (Frame)
       and then
         Frames.Layouts.Formal_Model.Frame_Payload_Layout_Matches_Model
           (Frame, Layout),
     Post   =>
       (Status = Success)
       = (AdaBee.MAC.Frames.Layouts.Frame_Payload_Length (Layout) > 0);
   --  Extract the MAC command field from the frame.
   --
   --  This function succeeds if and only if the Frame contains a non-empty
   --  Frame Payload field.

   procedure Check_Header_IEs_Security_Level is new
     IE_Procedures.Generic_Check_IEs_Security_Level
       (Header_Field            =>
          AdaBee.MAC.Frames.Info_Elements.Headers.Header_Field,
        Check_IE_Security_Level =>
          IE_Procedures.Check_Header_IE_Security_Level,
        Lists                   =>
          AdaBee.MAC.Frames.Info_Elements.Headers.Lists,
        Lists_Lemmas            =>
          AdaBee.MAC.Frames.Info_Elements.Headers.Lemmas);

   procedure Check_Header_IEs_Key_Usage_Policy is new
     IE_Procedures.Generic_Check_IEs_Key_Usage_Policy
       (Header_Field              =>
          AdaBee.MAC.Frames.Info_Elements.Headers.Header_Field,
        Check_IE_Key_Usage_Policy =>
          IE_Procedures.Check_Header_IE_Key_Usage_Policy,
        Lists                     =>
          AdaBee.MAC.Frames.Info_Elements.Headers.Lists,
        Lists_Lemmas              =>
          AdaBee.MAC.Frames.Info_Elements.Headers.Lemmas);

   ------------------------------
   -- Lookup_Device_Descriptor --
   ------------------------------

   function Lookup_Device_Descriptor
     (Device_PAN_ID  : AdaBee.MAC.Frames.Headers.PAN_ID_Field;
      Device_Address : AdaBee.MAC.Frames.Headers.Variant_Address)
      return Security_Types.Sec_Device_List_Extended_Index
   is
      PAN_ID  : AdaBee.MAC.Frames.Headers.PAN_ID_Field;
      Address : AdaBee.MAC.Frames.Headers.Variant_Address;
   begin
      if Device_Address.Mode = Not_Present then
         PAN_ID := PIB.DB.MAC_PAN_ID;
      else
         PAN_ID := Device_PAN_ID;
      end if;

      if Device_Address.Mode = Not_Present then
         case PIB.DB.MAC_Coord_Short_Address is
            when 16#0000# .. 16#FFFD# =>
               Address :=
                 (Mode          => Short,
                  Short_Address => PIB.DB.MAC_Coord_Short_Address);

            when 16#FFFE#             =>
               Address :=
                 (Mode             => Extended,
                  Extended_Address => PIB.DB.MAC_Coord_Extended_Address);

            when 16#FFFF#             =>
               return Security_Types.No_Device;
         end case;
      else
         Address := Device_Address;
      end if;

      pragma Assert (Address.Mode in Short | Extended);

      for I in PIB.Sec_DB.Sec_Device_List'Range loop
         if PIB.Sec_DB.Sec_Device_List (I).PAN_ID = PAN_ID
           and then Address_Equal (Address, PIB.Sec_DB.Sec_Device_List (I))
         then
            return I;
         end if;
      end loop;

      return Security_Types.No_Device;
   end Lookup_Device_Descriptor;

   ---------------------------
   -- Lookup_Key_Descriptor --
   ---------------------------

   function Lookup_Key_Descriptor
     (Device_PAN_ID  : AdaBee.MAC.Frames.Headers.PAN_ID_Field;
      Device_Address : Frames.Headers.Variant_Address;
      Frame_Type     : AdaBee.MAC.Frames.Headers.Frame_Type_Field;
      ASH            : Frames.Headers.Variant_Aux_Security_Header)
      return Security_Types.Sec_Key_ID_Lookup_List_Extended_Index
   is
      use type AdaBee.MAC.Frames.Headers.Key_ID_Mode_Field;
      use type AdaBee.MAC.Frames.Headers.Key_Index_Field;
      use type AdaBee.MAC.Frames.Headers.Variant_Address;
      use all type AdaBee.Crypto.Key_ID;

      PAN_ID  : AdaBee.MAC.Frames.Headers.PAN_ID_Field;
      Address : AdaBee.MAC.Frames.Headers.Variant_Address;
   begin
      case ASH.Key_ID.Mode is
         when 0 =>
            --  Lookup the descriptor matching the device address and PAN ID.
            if Device_Address.Mode = Not_Present then
               PAN_ID := PIB.DB.MAC_PAN_ID;
            else
               PAN_ID := Device_PAN_ID;
            end if;

            if Device_Address.Mode = Not_Present and then Frame_Type = Beacon
            then
               Address :=
                 (Mode             => Extended,
                  Extended_Address => PIB.DB.MAC_Coord_Extended_Address);
            else
               Address := Device_Address;
            end if;

            for I in PIB.Sec_DB.Sec_Key_ID_Lookup_List'Range loop
               if PIB.Sec_DB.Sec_Key_ID_Lookup_List (I).Key_Item.Key.Key_ID
                 /= AdaBee.Crypto.No_Key
                 and then PIB.Sec_DB.Sec_Key_ID_Lookup_List (I).Key_ID_Mode = 0
                 and then
                   PIB.Sec_DB.Sec_Key_ID_Lookup_List (I).Key_Device_PAN_ID
                   = PAN_ID
                 and then
                   PIB.Sec_DB.Sec_Key_ID_Lookup_List (I).Key_Device_Addr
                   = Address
               then
                  return I;
               end if;
            end loop;

         when 1 =>
            --  Lookup the descriptor using the Key Index only
            for I in PIB.Sec_DB.Sec_Key_ID_Lookup_List'Range loop
               if PIB.Sec_DB.Sec_Key_ID_Lookup_List (I).Key_Item.Key.Key_ID
                 /= AdaBee.Crypto.No_Key
                 and then PIB.Sec_DB.Sec_Key_ID_Lookup_List (I).Key_ID_Mode = 1
                 and then
                   PIB.Sec_DB.Sec_Key_ID_Lookup_List (I).Key_Index
                   = ASH.Key_ID.Key_Index
               then
                  return I;
               end if;
            end loop;

         when 2 =>
            --  Lookup the key descriptor using the key index and 4-byte
            --  key source.
            for I in PIB.Sec_DB.Sec_Key_ID_Lookup_List'Range loop
               if PIB.Sec_DB.Sec_Key_ID_Lookup_List (I).Key_Item.Key.Key_ID
                 /= AdaBee.Crypto.No_Key
                 and then PIB.Sec_DB.Sec_Key_ID_Lookup_List (I).Key_ID_Mode = 2
                 and then
                   PIB.Sec_DB.Sec_Key_ID_Lookup_List (I).Key_Index
                   = ASH.Key_ID.Key_Index
                 and then
                   PIB.Sec_DB.Sec_Key_ID_Lookup_List (I).Key_Source_4
                   = ASH.Key_ID.Key_Source_4
               then
                  return I;
               end if;
            end loop;

         when 3 =>
            --  Lookup the key descriptor using the key index and 8-byte
            --  key source.
            for I in PIB.Sec_DB.Sec_Key_ID_Lookup_List'Range loop
               if PIB.Sec_DB.Sec_Key_ID_Lookup_List (I).Key_Item.Key.Key_ID
                 /= AdaBee.Crypto.No_Key
                 and then PIB.Sec_DB.Sec_Key_ID_Lookup_List (I).Key_ID_Mode = 3
                 and then
                   PIB.Sec_DB.Sec_Key_ID_Lookup_List (I).Key_Index
                   = ASH.Key_ID.Key_Index
                 and then
                   PIB.Sec_DB.Sec_Key_ID_Lookup_List (I).Key_Source_8
                   = ASH.Key_ID.Key_Source_8
               then
                  return I;
               end if;
            end loop;

      end case;

      return Security_Types.No_Key;
   end Lookup_Key_Descriptor;

   ------------------------
   -- Lookup_MAC_Command --
   ------------------------

   procedure Lookup_MAC_Command
     (Frame       : Byte_Array;
      Layout      : AdaBee.MAC.Frames.Layouts.Frame_Layout;
      Status      : out Status_Code;
      MAC_Command : out Bits_8) is
   begin
      if Layout.Frame_Payload_Last < Layout.Frame_Payload_First then
         --  There is no frame payload after the payload IEs

         MAC_Command := 0;
         Status := Malformed_Frame;
      else
         --  The MAC command is the first byte after the payload IEs
         --  (i.e. the first byte of the frame payload field).

         MAC_Command := Frame (Layout.Frame_Payload_First);
         Status := Success;
      end if;
   end Lookup_MAC_Command;

   ---------------------------
   -- Lookup_Security_Level --
   ---------------------------

   function Lookup_Security_Level
     (Frame_Type     : AdaBee.MAC.Frames.Headers.Frame_Type_Field;
      MAC_Command_ID : Bits_8)
      return Security_Types.Sec_Security_Level_List_Extended_Index is
   begin
      for I in PIB.Sec_DB.Sec_Security_Level_List'Range loop
         if PIB.Sec_DB.Sec_Security_Level_List (I).Frame_Types (Frame_Type)
         then
            if Frame_Type /= MAC_Command then
               return I;

            elsif MAC_Command_ID
                  in PIB.Sec_DB.Sec_Security_Level_List (I).Command_IDs'Range
              and then
                PIB.Sec_DB.Sec_Security_Level_List (I).Command_IDs
                  (MAC_Command_ID)
            then
               return I;
            end if;
         end if;
      end loop;

      return Security_Types.No_Security_Level;
   end Lookup_Security_Level;

   -----------------------------
   -- Unsecure_Incoming_Frame --
   -----------------------------

   procedure Unsecure_Incoming_Frame
     (Frame               : in out Byte_Array;
      MHR                 : AdaBee.MAC.Frames.Headers.Valid_MAC_Header;
      Layout              : in out AdaBee.MAC.Frames.Layouts.Frame_Layout;
      Payload_IEs_Present : Boolean;
      IE_Status_List      : out IE_Status_Array;
      Status              : out Status_Code) is
   begin
      if MHR.Aux_Security_Header.Security_Enabled = Enabled then
         Unsecure_Incoming_Frame_Security_Enabled
           (Frame               => Frame,
            MHR                 => MHR,
            Layout              => Layout,
            Payload_IEs_Present => Payload_IEs_Present,
            IE_Status_List      => IE_Status_List,
            Status              => Status);
      else
         Unsecure_Incoming_Frame_Security_Disabled
           (Frame               => Frame,
            MHR                 => MHR,
            Layout              => Layout,
            Payload_IEs_Present => Payload_IEs_Present,
            IE_Status_List      => IE_Status_List,
            Status              => Status);
      end if;

      if Status /= Success then
         Metrics.MAC_Security_Failure := Metrics.MAC_Security_Failure + 1;
      end if;
   end Unsecure_Incoming_Frame;

   ----------------------------------------------
   -- Unsecure_Incoming_Frame_Security_Enabled --
   ----------------------------------------------

   procedure Unsecure_Incoming_Frame_Security_Enabled
     (Frame               : in out Byte_Array;
      MHR                 : AdaBee.MAC.Frames.Headers.Valid_MAC_Header;
      Layout              : in out AdaBee.MAC.Frames.Layouts.Frame_Layout;
      Payload_IEs_Present : Boolean;
      IE_Status_List      : out IE_Status_Array;
      Status              : out Status_Code)
   is
      use type Security_Types.Frame_Counter_Number;
      use all type Frames.Headers.Frame_Version_Field;

      Frame_Old : constant Byte_Array := Frame
      with Ghost;

      Layout_Old : constant AdaBee.MAC.Frames.Layouts.Frame_Layout := Layout
      with Ghost, Relaxed_Initialization;

      PAN_ID              : AdaBee.MAC.Frames.Headers.PAN_ID_Field;
      Key_Index           :
        Security_Types.Sec_Key_ID_Lookup_List_Extended_Index;
      Device_Index        : Security_Types.Sec_Device_List_Extended_Index;
      SL_Index            :
        Security_Types.Sec_Security_Level_List_Extended_Index;
      Frame_Counter_Check : Security_Types.Frame_Counter_Number;
      MAC_Command         : Bits_8;

   begin
      --  The steps here are defined in Section 9.2.4 of IEEE 802.15.4-2024

      --  a) Check legacy security

      if MHR.Frame_Version = IEEE_802_15_4_2003 then
         Status := Unsupported_Legacy;
         return;
      end if;

      --  b) Check for macSecurityEnabled

      if not PIB.DB.MAC_Security_Enabled then
         Status := Unsupported_Security;
         return;
      end if;

      --  c) Parse Auxiliary Security Header field.
      --
      --  The aux. security header is already parsed and stored in the MHR
      --  record before this procedure is called, so all that is remaining here
      --  is to check the security level.

      if MHR.Aux_Security_Header.Security_Level = None then
         Status := Unsupported_Security;
         return;
      end if;

      --  d) Obtain source address

      if MHR.Source_PAN_ID.Present then
         PAN_ID := MHR.Source_PAN_ID.PAN_ID;
      elsif MHR.Destination_PAN_ID.Present then
         PAN_ID := MHR.Destination_PAN_ID.PAN_ID;
      else
         PAN_ID := PIB.DB.MAC_PAN_ID;
      end if;

      --  e) Obtain KeyDescriptor

      Key_Index :=
        Lookup_Key_Descriptor
          (Device_PAN_ID  => PAN_ID,
           Device_Address => MHR.Source_Address,
           Frame_Type     => MHR.Frame_Type,
           ASH            => MHR.Aux_Security_Header);

      if Key_Index = Security_Types.No_Key then
         Status := Unavailable_Key;
         return;
      end if;

      --  f) Obtain DeviceDescriptor

      Device_Index := Lookup_Device_Descriptor (PAN_ID, MHR.Source_Address);

      if Device_Index = Security_Types.No_Device then
         Status := Unavailable_Device;
         return;
      end if;

      --  g) Obtain frame counter

      if not PIB.Sec_DB.Sec_Key_ID_Lookup_List (Key_Index)
               .Key_Item
               .Frame_Counter_Per_Key
      then
         Frame_Counter_Check :=
           PIB.Sec_DB.Sec_Device_List (Device_Index).Device_Min_Frame_Counter;

      else
         Frame_Counter_Check :=
           PIB.Sec_DB.Sec_Key_ID_Lookup_List (Key_Index)
             .Key_Item
             .Key_Device_Frame_Counter_List (Device_Index);
      end if;

      --  h) Check frame counter

      if Frame_Counter_Check = Security_Types.Frame_Counter_Number'Last then
         Status := Counter_Error;
         return;
      end if;

      --  i) Unsecure frame

      AEAD_Transforms.AEAD_Inverse_Transformation
        (Frame         => Frame,
         MHR           => MHR,
         Layout        => Layout,
         Key           =>
           PIB.Sec_DB.Sec_Key_ID_Lookup_List (Key_Index).Key_Item.Key,
         Device        => PIB.Sec_DB.Sec_Device_List (Device_Index),
         Frame_Counter => Frame_Counter_Check,
         Status        => Status);

      if Status /= Success then
         return;
      end if;

      --  j) Store frame counter

      if not PIB.Sec_DB.Sec_Key_ID_Lookup_List (Key_Index)
               .Key_Item
               .Frame_Counter_Per_Key
      then
         PIB.Sec_DB.Sec_Device_List (Device_Index).Device_Min_Frame_Counter :=
           @ + 1;

      else
         PIB.Sec_DB.Sec_Key_ID_Lookup_List (Key_Index)
           .Key_Item
           .Key_Device_Frame_Counter_List (Device_Index) :=
           @ + 1;
      end if;

      --  k) Obtain SecurityLevelDescriptor

      --  First, we need to decode the layout of the MAC payload field to
      --  extract the MAC command (if present) to feed into the security level
      --  lookup procedure.

      AdaBee.MAC.Frames.Payloads.Decode_MAC_Payload_Layout
        (Frame               => Frame,
         MHR                 => MHR,
         Layout              => Layout,
         Payload_IEs_Present => Payload_IEs_Present,
         Status              => Status);

      if Status /= Success then
         return;
      end if;

      if MHR.Frame_Type = AdaBee.MAC.Frames.Headers.MAC_Command then
         Lookup_MAC_Command
           (Frame       => Frame,
            Layout      => Layout,
            Status      => Status,
            MAC_Command => MAC_Command);

         --  Lookup_MAC_Command fails if the frame payload field is empty

         if Status /= Success then
            return;
         end if;
      else
         MAC_Command := 0;
      end if;

      SL_Index := Lookup_Security_Level (MHR.Frame_Type, MAC_Command);

      if SL_Index = Security_Types.No_Security_Level then
         Status := Unavailable_Security_Level;
         return;
      end if;

      --  Reduce proof context size to improve proof efficiency

      pragma
        Assert_And_Cut
          (SL_Index in PIB.Sec_DB.Sec_Security_Level_List'Range
           and then Key_Index in PIB.Sec_DB.Sec_Key_ID_Lookup_List'Range
           and then Device_Index in PIB.Sec_DB.Sec_Device_List'Range
           and then MHR.Aux_Security_Header.Security_Level /= None

           and then Layout'Initialized

           and then Layout_Old.Header_IEs_First'Initialized
           and then Layout_Old.Header_IEs_Last'Initialized
           and then Layout_Old.MAC_Payload_First'Initialized
           and then Layout_Old.MAC_Payload_Last'Initialized
           and then Layout_Old.MAC_Payload_Last_Before_MIC'Initialized

           and then Layout.Header_IEs_First = Layout_Old.Header_IEs_First
           and then Layout.Header_IEs_Last = Layout_Old.Header_IEs_Last
           and then Layout.MAC_Payload_First = Layout_Old.MAC_Payload_First
           and then Layout.MAC_Payload_Last = Layout_Old.MAC_Payload_Last
           and then
             Layout.MAC_Payload_Last_Before_MIC
             = Layout_Old.MAC_Payload_Last_Before_MIC

           and then
             (for all I in Frame'Range =>
                (if I
                    not in Layout.MAC_Payload_First .. Layout.MAC_Payload_Last
                 then Frame (I) = Frame_Old (I)))

           and then
             Frames.Headers.Encoder_Model.MHR_Equal_Excluding_IEs (MHR, Frame)
           and then Frames.Headers.Decoder_Model.Is_MHR_Valid (Frame)
           and then
             Frames.Headers.Decoder_Model.MHR_Length (Frame)
             = Frames.Headers.Decoder_Model.MHR_Length (Frame_Old)

           and then
             Frames.Layouts.Formal_Model.Layout_Header_IEs_Valid
               (Frame, Layout)
           and then Frames.Headers.Decoder_Model.Is_Payload_IE_Valid (Frame)

           and then
             Payload_IEs_Present
             = Frames.Headers.Decoder_Model.Is_Payload_IE_Present (Frame)

           and then
             (if Payload_IEs_Present
              then
                Frames.Info_Elements.Payloads.Payload_And_Nested_IE_Lists_Valid
                  (Frame
                     (Layout.MAC_Payload_First .. Layout.Payload_IEs_Last)))

           and then
             Frames.Layouts.Formal_Model.Layout_Matches_Model (Frame, Layout));

      --  l) Check IE security

      if MHR.IE_Present = Present then
         if PIB.Sec_DB.Sec_Security_Level_List (SL_Index)
              .IE_Security_Level_Descriptor_List_Length
           = 0
         then
            --  Case a) in Section 9.2.8 of IEEE 802.15.4-2024
            IE_Status_List := [others => Passed];

         else
            IE_Status_List := [others => Failed];

            declare
               C_Key_Index :
                 constant Security_Types.Sec_Key_ID_Lookup_List_Index :=
                   Key_Index;
               --  The borrow below cannot depend on the mutable variable
               --  Key_Index, so use a constant instead.

               Key_Desc :
                 constant not null access constant
                   Security_Types.Key_Descriptor :=
                   PIB.Sec_DB.Sec_Key_ID_Lookup_List (C_Key_Index)
                     .Key_Item'Access;
            begin
               Check_Header_IEs_Security_Level
                 (IE_List              =>
                    Frame (Layout.Header_IEs_First .. Layout.Header_IEs_Last),
                  Device_Desc          =>
                    PIB.Sec_DB.Sec_Device_List (Device_Index),
                  SL_Desc              =>
                    PIB.Sec_DB.Sec_Security_Level_List (SL_Index),
                  Key_Desc             => Key_Desc,
                  Frame_Security_Level => None,
                  IE_Status_List       =>
                    IE_Status_List
                      (Layout.Header_IEs_First .. Layout.Header_IEs_Last));

               if Payload_IEs_Present then
                  IE_Procedures.Check_Payload_And_Nested_IEs_Security_Level
                    (IE_List              =>
                       Frame
                         (Layout.MAC_Payload_First .. Layout.Payload_IEs_Last),
                     Device_Desc          =>
                       PIB.Sec_DB.Sec_Device_List (Device_Index),
                     SL_Desc              =>
                       PIB.Sec_DB.Sec_Security_Level_List (SL_Index),
                     Key_Desc             => Key_Desc,
                     Frame_Security_Level => None,
                     IE_Status_List       =>
                       IE_Status_List
                         (Layout.MAC_Payload_First
                          .. Layout.Payload_IEs_Last));
               end if;
            end;
         end if;

      else
         --  No IEs are present
         IE_Status_List := [others => Failed];
      end if;

      pragma Assert (IE_Status_List'Initialized);

      --  m) Check IE key usage policy

      if MHR.IE_Present = Present
        and then
          PIB.Sec_DB.Sec_Security_Level_List (SL_Index)
            .IE_Security_Level_Descriptor_List_Length
          > 0
      then
         Check_Header_IEs_Key_Usage_Policy
           (IE_List        =>
              Frame (Layout.Header_IEs_First .. Layout.Header_IEs_Last),
            Key_Desc       =>
              PIB.Sec_DB.Sec_Key_ID_Lookup_List (Key_Index).Key_Item,
            Frame_Type     => MHR.Frame_Type,
            MAC_Command_ID => MAC_Command,
            IE_Status_List =>
              IE_Status_List
                (Layout.Header_IEs_First .. Layout.Header_IEs_Last));

         if Payload_IEs_Present then
            IE_Procedures.Check_Payload_And_Nested_IEs_Key_Usage_Policy
              (IE_List        =>
                 Frame (Layout.MAC_Payload_First .. Layout.Payload_IEs_Last),
               Key_Desc       =>
                 PIB.Sec_DB.Sec_Key_ID_Lookup_List (Key_Index).Key_Item,
               Frame_Type     => MHR.Frame_Type,
               MAC_Command_ID => MAC_Command,
               IE_Status_List =>
                 IE_Status_List
                   (Layout.MAC_Payload_First .. Layout.Payload_IEs_Last));
         end if;
      end if;

      --  n) Check security level

      --  Ref. IEEE 802.15.4-2024 Section 9.2.10

      if PIB.Sec_DB.Sec_Security_Level_List (SL_Index).Allowed_Security_Levels
           (PIB.Sec_DB.Sec_Key_ID_Lookup_List (Key_Index)
              .Key_Item
              .Key
              .AEAD_Algorithm,
            MHR.Aux_Security_Header.Security_Level)
      then
         --  Result is PASSED
         null;

      else
         --  Step b) of the security level checking procedure
         --  (Section 9.2.10) does not apply here since the SecurityLevel
         --  cannot be 0x00 (none).
         pragma Assert (MHR.Aux_Security_Header.Security_Level /= None);

         Status := Improper_Security_Level;
         return;
      end if;

      --  o) Check key usage policy

      if not Check_Key_Usage_Policy
               (PIB.Sec_DB.Sec_Key_ID_Lookup_List (Key_Index).Key_Item,
                MHR.Frame_Type,
                MAC_Command)
      then
         Status := Improper_Key_Type;
         return;
      end if;

      --  p) Return unsecured frame

      Status := Success;

   end Unsecure_Incoming_Frame_Security_Enabled;

   -----------------------------------------------
   -- Unsecure_Incoming_Frame_Security_Disabled --
   -----------------------------------------------

   procedure Unsecure_Incoming_Frame_Security_Disabled
     (Frame               : Byte_Array;
      MHR                 : AdaBee.MAC.Frames.Headers.Valid_MAC_Header;
      Layout              : in out AdaBee.MAC.Frames.Layouts.Frame_Layout;
      Payload_IEs_Present : Boolean;
      IE_Status_List      : out IE_Status_Array;
      Status              : out Status_Code)
   is
      PAN_ID       : AdaBee.MAC.Frames.Headers.PAN_ID_Field;
      Device_Index : Security_Types.Sec_Device_List_Extended_Index;
      SL_Index     : Security_Types.Sec_Security_Level_List_Extended_Index;
      SL_Result    : Security_Level_Status;
      MAC_Command  : Bits_8;
   begin

      --  The steps here are defined in Section 9.2.5 of IEEE 802.15.4-2024

      --  a) Check for macSecurityEnabled

      if not PIB.DB.MAC_Security_Enabled then
         IE_Status_List := [others => Passed];

         AdaBee.MAC.Frames.Payloads.Decode_MAC_Payload_Layout
           (Frame               => Frame,
            MHR                 => MHR,
            Layout              => Layout,
            Payload_IEs_Present => Payload_IEs_Present,
            Status              => Status);

         return;
      end if;

      --  b) Obtain source address

      if MHR.Source_PAN_ID.Present then
         PAN_ID := MHR.Source_PAN_ID.PAN_ID;
      elsif MHR.Destination_PAN_ID.Present then
         PAN_ID := MHR.Destination_PAN_ID.PAN_ID;
      else
         PAN_ID := PIB.DB.MAC_PAN_ID;
      end if;

      --  c) Obtain DeviceDescriptor

      Device_Index := Lookup_Device_Descriptor (PAN_ID, MHR.Source_Address);

      if Device_Index = Security_Types.No_Device then
         Status := Unavailable_Device;
         return;
      end if;

      --  d) Obtain SecurityLevelDescriptor

      --  First, we need to decode the layout of the MAC payload field to
      --  extract the MAC command (if present) to feed into the security level
      --  lookup procedure.

      AdaBee.MAC.Frames.Payloads.Decode_MAC_Payload_Layout
        (Frame               => Frame,
         MHR                 => MHR,
         Layout              => Layout,
         Payload_IEs_Present => Payload_IEs_Present,
         Status              => Status);

      if Status /= Success then
         return;
      end if;

      if MHR.Frame_Type = AdaBee.MAC.Frames.Headers.MAC_Command then
         Lookup_MAC_Command
           (Frame       => Frame,
            Layout      => Layout,
            Status      => Status,
            MAC_Command => MAC_Command);

         --  Lookup_MAC_Command fails if the frame payload field is empty

         if Status /= Success then
            return;
         end if;
      else
         MAC_Command := 0;
      end if;

      SL_Index := Lookup_Security_Level (MHR.Frame_Type, MAC_Command);

      if SL_Index = Security_Types.No_Security_Level then
         Status := Unavailable_Security_Level;
         return;
      end if;

      --  e) Check IE security

      if MHR.IE_Present = Present then
         if PIB.Sec_DB.Sec_Security_Level_List (SL_Index)
              .IE_Security_Level_Descriptor_List_Length
           = 0
         then
            --  Case a) in Section 9.2.8 of IEEE 802.15.4-2024
            IE_Status_List := [others => Passed];

         else
            IE_Status_List := [others => Failed];

            Check_Header_IEs_Security_Level
              (IE_List              =>
                 Frame (Layout.Header_IEs_First .. Layout.Header_IEs_Last),
               Device_Desc          =>
                 PIB.Sec_DB.Sec_Device_List (Device_Index),
               SL_Desc              =>
                 PIB.Sec_DB.Sec_Security_Level_List (SL_Index),
               Key_Desc             => null,
               Frame_Security_Level => None,
               IE_Status_List       =>
                 IE_Status_List
                   (Layout.Header_IEs_First .. Layout.Header_IEs_Last));

            if Payload_IEs_Present then
               IE_Procedures.Check_Payload_And_Nested_IEs_Security_Level
                 (IE_List              =>
                    Frame
                      (Layout.MAC_Payload_First .. Layout.Payload_IEs_Last),
                  Device_Desc          =>
                    PIB.Sec_DB.Sec_Device_List (Device_Index),
                  SL_Desc              =>
                    PIB.Sec_DB.Sec_Security_Level_List (SL_Index),
                  Key_Desc             => null,
                  Frame_Security_Level => None,
                  IE_Status_List       =>
                    IE_Status_List
                      (Layout.MAC_Payload_First .. Layout.Payload_IEs_Last));
            end if;
         end if;

      else
         --  No IEs are present
         IE_Status_List := [others => Failed];
      end if;

      --  f) Check security level

      --  First, perform the incoming security level checking procedure as per
      --  Section 9.2.10 of IEEE 802.15.4-2024.
      --
      --  Note that step a) of Section 9.2.10 does not apply here because the
      --  incoming frame does not have a key descriptor.

      if PIB.Sec_DB.Sec_Security_Level_List (SL_Index)
           .Device_Override_Security_Levels
      then
         SL_Result := Conditionally_Passed;
      else
         SL_Result := Failed;
      end if;

      --  Second, perform the check as per step f) of Section 9.2.5

      if SL_Result = Failed
        or else not PIB.Sec_DB.Sec_Device_List (Device_Index).Exempt
      then
         Status := Improper_Security_Level;
         return;
      end if;

      --  g) Return frame

      Status := Success;

   end Unsecure_Incoming_Frame_Security_Disabled;

end AdaBee.MAC.MLME.Security_Procedures;
