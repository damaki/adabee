--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--
with AdaBee.MAC.Frames.Headers;
with AdaBee.MAC.Frames.Info_Elements.Headers;
with AdaBee.MAC.Frames.Info_Elements.Nested;
with AdaBee.MAC.Frames.Info_Elements.Payloads;
with AdaBee.Crypto;

with Adabee_Mlme_Config;

--  This package defines the data types for the security-related MAC PIB
--  attributes defined in Section 9.5 of IEEE 802.15.4-2024.
--
--  The memory usage of these PIB attributes, as described by the standard, can
--  be quite large. To reduce the memory usage of these types, the maximum
--  sizes of lists are limited using compile-time constants. These constants
--  are configurable via Alire crate configuration variables to allow them to
--  be tuned to application-specific requirements.
--
--  Packed records and arrays are also used to further reduce memory
--  consumption.

package AdaBee.MAC.MLME.Security_Types
  with SPARK_Mode
is
   use type AdaBee.MAC.Frames.Headers.Key_ID_Mode_Field;
   use type AdaBee.MAC.Frames.Headers.Key_Index_Field;
   use type AdaBee.MAC.Frames.Headers.PAN_ID_Field;
   use type AdaBee.MAC.Frames.Headers.Variant_Address;
   use all type AdaBee.MAC.Frames.Headers.Address_Mode_Field;
   use all type AdaBee.MAC.Frames.Headers.Frame_Type_Field;
   use all type AdaBee.MAC.Frames.Headers.Security_Level_Field;
   use all type AdaBee.Crypto.Algorithm_Kind;

   type Frame_Counter_Number is range 0 .. 2 ** 32 - 1 with Size => 32;

   -----------------------
   -- Device List Index --
   -----------------------

   type Sec_Device_List_Index is
     range 1 .. Adabee_Mlme_Config.Sec_Device_List_Max_Length;

   subtype Sec_Device_List_Extended_Index is
     AdaBee.MAC.MLME.Security_Types.Sec_Device_List_Index'Base
       range AdaBee.MAC.MLME.Security_Types.Sec_Device_List_Index'First
             - 1
             .. AdaBee.MAC.MLME.Security_Types.Sec_Device_List_Index'Last;

   No_Device : constant Sec_Device_List_Extended_Index :=
     Sec_Device_List_Extended_Index'First;

   -------------------------
   -- Key ID Lookup Index --
   -------------------------

   type Sec_Key_ID_Lookup_List_Index is
     range 1 .. Adabee_Mlme_Config.Sec_Key_ID_Lookup_List_Max_Length;

   subtype Sec_Key_ID_Lookup_List_Extended_Index is
     Security_Types.Sec_Key_ID_Lookup_List_Index'Base
       range Security_Types.Sec_Key_ID_Lookup_List_Index'First
             - 1
             .. Security_Types.Sec_Key_ID_Lookup_List_Index'Last;

   No_Key : constant Sec_Key_ID_Lookup_List_Extended_Index :=
     Sec_Key_ID_Lookup_List_Extended_Index'First;

   -------------------------------
   -- Security Level List Index --
   -------------------------------

   type Sec_Security_Level_List_Index is
     range 1 .. Adabee_Mlme_Config.Sec_Security_Level_List_Max_Length;

   subtype Sec_Security_Level_List_Extended_Index is
     Security_Types.Sec_Security_Level_List_Index'Base
       range Security_Types.Sec_Security_Level_List_Index'First
             - 1
             .. Security_Types.Sec_Security_Level_List_Index'Last;

   No_Security_Level : constant Sec_Security_Level_List_Extended_Index :=
     Sec_Security_Level_List_Extended_Index'First;

   -----------------------------
   -- secKeyIeUsageDescriptor --
   -----------------------------

   --  Ref. IEEE 802.15.4-2024 Table 9-14

   type IE_Kind is (Header_IE, Payload_IE, Nested_Short_IE, Nested_Long_IE)
   with Size => 2;

   type Key_IE_Usage_Descriptor (Key_IE_Type : IE_Kind := Header_IE) is record
      case Key_IE_Type is
         when Header_IE =>
            Header_Key_IE_ID :
              AdaBee.MAC.Frames.Info_Elements.Headers.Element_ID_Field := 0;

         when Payload_IE =>
            Payload_Key_IE_ID :
              AdaBee.MAC.Frames.Info_Elements.Payloads.Group_ID_Field := 0;

         when Nested_Short_IE =>
            Nested_Short_Key_IE_ID :
              AdaBee.MAC.Frames.Info_Elements.Nested.Short_Sub_ID_Field := 0;

         when Nested_Long_IE =>
            Nested_Long_Key_IE_ID :
              AdaBee.MAC.Frames.Info_Elements.Nested.Long_Sub_ID_Field := 0;
      end case;
   end record
   with Size => 16;
   --  secKeyIeUsageDescriptor

   ---------------------------
   -- secKeyUsageDescriptor --
   ---------------------------

   --  Ref. IEEE 802.15.4-2024 Table 9-13

   --  Arrays of secIeUsageDescriptor

   type Key_IE_Usage_Descriptor_Count is
     range 0 .. Adabee_Mlme_Config.Sec_Max_Key_IE_Usage_Descriptors
   with Size => 6;

   type Key_IE_Usage_Descriptor_Array is
     array (Key_IE_Usage_Descriptor_Count range <>) of Key_IE_Usage_Descriptor
   with Pack;

   Key_IE_Usage_Descriptor_List_Max_Bit_Size : constant :=
     Adabee_Mlme_Config.Sec_Max_Key_IE_Usage_Descriptors * 16;

   --  To reduce memory usage, multiple MAC commands (secKeyUsageCommandId)
   --  are packed into the same secKeyUsageDescriptor. This allows a single
   --  secKeyUsageDescriptor to be used in cases where multiple MAC commands
   --  share the same secKeyIeUsageDescriptorList. Likewise for the frame type.
   --
   --  Supporting all 256 possible MAC command values as a packed Boolean array
   --  would require 32 bytes, but this is further reduced to 8 bytes by
   --  limiting the range of allowed values for the MAC command to the values
   --  defined in Table 7-11 of IEEE 802.15.4-2024, plus additional commands
   --  defined in the IEEE Std 805.15 ANA database (January 2026), which
   --  define MAC commands up to 0x34.

   type MAC_Command_Boolean_Array is
     array (Interfaces.Unsigned_8 range 16#01# .. 16#3A#) of Boolean
   with Pack, Size => 58;

   type Frame_Type_Boolean_Array is
     array (AdaBee.MAC.Frames.Headers.Frame_Type_Field) of Boolean
   with Pack;

   type Key_Usage_Descriptor is record
      Key_IE_Usage_Descriptor_List :
        Key_IE_Usage_Descriptor_Array
          (1 .. Key_IE_Usage_Descriptor_Count'Last) := [others => <>];

      Key_IE_Usage_Descriptor_List_Length : Key_IE_Usage_Descriptor_Count := 0;

      Key_Usage_Frame_Types : Frame_Type_Boolean_Array := [others => False];
      Key_Usage_Command_IDs : MAC_Command_Boolean_Array := [others => False];
   end record
   with
     Size => 72 + (Adabee_Mlme_Config.Sec_Max_Key_IE_Usage_Descriptors * 16);
   --  secKeyUsageDescriptor

   for Key_Usage_Descriptor use
     record
       Key_IE_Usage_Descriptor_List_Length at 0 range 0 .. 5;
       Key_Usage_Command_IDs               at 0 range 6 .. 63;

       Key_IE_Usage_Descriptor_List at 0
         range 64 .. 64 + Key_IE_Usage_Descriptor_List_Max_Bit_Size - 1;

       Key_Usage_Frame_Types at 0
         range 64 + Key_IE_Usage_Descriptor_List_Max_Bit_Size
               .. 64 + Key_IE_Usage_Descriptor_List_Max_Bit_Size + 7;
     end record;

   ----------------------------------------
   -- secKeyDeviceFrameCounterDescriptor --
   ----------------------------------------

   --  Ref. IEEE 802.15.4-2024 Table 9-12

   --  This implementation does not store secKeyDeviceFrameCounterDescriptor
   --  objects in the secKeyDescriptor. Instead, the secKeyDeviceFrameCounter
   --  list in the secKeyDescriptor is a flat array of frame counters, where
   --  each index corresponds to the device in the secDeviceList at the same
   --  index.
   --
   --  This is done to:
   --   a) reduce memory consumption (no need to store the device address in
   --      both the secDeviceList and the secKeyDescriptor);
   --   b) ensure a 1-1 mapping between each device descriptor and its per-key
   --      frame counter in the key descriptor, thus prevening any possibility
   --      a device appearing in one list but not the other;
   --   c) ensure O(1) lookup of the per-key device frame counter once the
   --      device descriptor is known, as its index is used to lookup the
   --      frame counter.

   ----------------------
   -- secKeyDescriptor --
   ----------------------

   --  Ref. IEEE 802.15.4-2024 Table 9-11

   type Device_Frame_Counter_Array_Array is
     array (Sec_Device_List_Index range <>) of Frame_Counter_Number;

   type Key_Holder
     (AEAD_Algorithm    : AdaBee.Crypto.Algorithm_Kind := AES_128_CCM_Star;
      Contains_Key_Data : Boolean := False)
   is record
      case Contains_Key_Data is
         when True =>
            case AEAD_Algorithm is
               when AES_128_CCM_Star | AES_128_CCM =>
                  Key_128 : aliased Byte_Array (1 .. 16) := [others => 0];

               when AES_256_CCM =>
                  Key_256 : aliased Byte_Array (1 .. 32) := [others => 0];
            end case;

         when False =>
            Key_ID : AdaBee.Crypto.Key_ID := AdaBee.Crypto.No_Key;
      end case;
   end record;
   --  Encapsulates an encryption key.
   --
   --  This record holds either the raw key material, or an ID that refers to
   --  the key, depending on the setting of Contains_Key_Data. This allows for
   --  keys to be securely stored in a platform-specific crypto engine instead
   --  of storing them as plaintext in memory.

   type Key_Usage_Descriptor_Count is
     range 0 .. Adabee_Mlme_Config.Sec_Max_Key_Usage_Descriptors
   with Size => 6;

   type Key_Usage_Descriptor_Array is
     array (Key_Usage_Descriptor_Count range <>) of Key_Usage_Descriptor;

   type Key_Descriptor (Frame_Counter_Per_Key : Boolean := True) is record
      Key : Key_Holder := (others => <>);

      Key_Device_Frame_Counter_List :
        Device_Frame_Counter_Array_Array
          (1 .. Adabee_Mlme_Config.Sec_Device_List_Max_Length) :=
          [others => 0];
      --  List of per-device frame counters for this key.
      --
      --  Each index in this array maps to the device's index in the
      --  secDeviceList PIB attribute.

      Key_Usage_Descriptor_List :
        Key_Usage_Descriptor_Array (1 .. Key_Usage_Descriptor_Count'Last) :=
          [others => <>];

      Key_Usage_Descriptor_List_Length : Key_Usage_Descriptor_Count := 0;

      case Frame_Counter_Per_Key is
         when True =>
            Key_Frame_Counter : Frame_Counter_Number := 0;

         when False =>
            null;
      end case;
   end record;
   --  secKeyDescriptor

   ------------------------------
   -- secKeyIdLookupDescriptor --
   ------------------------------

   --  Ref. IEEE 802.15.4-2024 Table 9.5.3

   type Key_ID_Lookup_Descriptor
     (Key_ID_Mode : AdaBee.MAC.Frames.Headers.Key_ID_Mode_Field := 0)
   is record
      Key_Item : aliased Key_Descriptor := (others => <>);

      case Key_ID_Mode is
         when 0 =>
            Key_Device_PAN_ID : AdaBee.MAC.Frames.Headers.PAN_ID_Field := 0;

            Key_Device_Addr : AdaBee.MAC.Frames.Headers.Variant_Address :=
              (Mode => Not_Present);

         when 1 | 2 | 3 =>
            Key_Index : AdaBee.MAC.Frames.Headers.Key_Index_Field := 0;

            case Key_ID_Mode is
               when 0 | 1 =>
                  null;

               when 2 =>
                  Key_Source_4 : Byte_Array (1 .. 4) := [others => 0];

               when 3 =>
                  Key_Source_8 : Byte_Array (1 .. 8) := [others => 0];
            end case;
      end case;
   end record;
   --  secKeyIdLookupDescriptor

   function Key_ID_Equal
     (Left, Right : Security_Types.Key_ID_Lookup_Descriptor) return Boolean
   is (Left.Key_ID_Mode = Right.Key_ID_Mode
       and then
         (case Left.Key_ID_Mode is
            when 0 =>
              Left.Key_Device_PAN_ID = Right.Key_Device_PAN_ID
              and then Left.Key_Device_Addr = Right.Key_Device_Addr,

            when 1 => Left.Key_Index = Right.Key_Index,

            when 2 =>
              Left.Key_Index = Right.Key_Index
              and then Left.Key_Source_4 = Right.Key_Source_4,

            when 3 =>
              Left.Key_Index = Right.Key_Index
              and then Left.Key_Source_8 = Right.Key_Source_8));
   --  Compare two key ID lookup descriptors and compare their key IDs for
   --  equality.
   --
   --  For key mode 0, the device PAN ID and device address are also compared.

   function Key_ID_Equal
     (Left  : Security_Types.Key_ID_Lookup_Descriptor;
      Right : Frames.Headers.Variant_Key_ID) return Boolean
   is (Left.Key_ID_Mode = Right.Mode
       and then
         (case Left.Key_ID_Mode is
            when 0 => True,

            when 1 => Left.Key_Index = Right.Key_Index,

            when 2 =>
              Left.Key_Index = Right.Key_Index
              and then Left.Key_Source_4 = Right.Key_Source_4,

            when 3 =>
              Left.Key_Index = Right.Key_Index
              and then Left.Key_Source_8 = Right.Key_Source_8));
   --  Compare the key ID information from a Key_ID_Lookup_Descriptor and
   --  a Variant_Key_ID for equality

   -------------------------
   -- secDeviceDescriptor --
   -------------------------

   --  Ref. IEEE 802.15.4-2024 Table 9-15

   type Device_Descriptor is record
      PAN_ID        : AdaBee.MAC.Frames.Headers.PAN_ID_Field := 0;
      Short_Address : AdaBee.MAC.Frames.Headers.Short_Address_Field :=
        Frames.Headers.Invalid_Short_Address;

      Ext_Address : AdaBee.MAC.Frames.Headers.Extended_Address_Field :=
        Frames.Headers.Broadcast_Extended_Address;

      Exempt : Boolean := False;

      Device_Min_Frame_Counter : Frame_Counter_Number := 0;
   end record
   with Size => 17 * 8;
   --  secDeviceDescriptor

   for Device_Descriptor use
     record
       Ext_Address              at 0 range 0 .. 63;
       Device_Min_Frame_Counter at 0 range 64 .. 95;
       Short_Address            at 0 range 96 .. 111;
       PAN_ID                   at 0 range 112 .. 127;
       Exempt                   at 0 range 128 .. 135;
     end record;

   ----------------------------------
   -- secIeSecurityLevelDescriptor --
   ----------------------------------

   --  Ref. IEEE 802.15.4-2024 Table 9-17

   type Allowed_Security_Levels_Array is
     array (AdaBee.Crypto.Algorithm_Kind,
            AdaBee.MAC.Frames.Headers.Security_Level_Field)
     of Boolean
   with Component_Size => 1, Size => 32;

   type IE_Security_Level_Descriptor (IE_Type : IE_Kind := Header_IE) is record
      IE_Allowed_Security_Levels : Allowed_Security_Levels_Array :=
        [others => [others => False]];

      IE_Device_Override_Security_Levels : Boolean := False;

      case IE_Type is
         when Header_IE =>
            Header_IE_ID : Frames.Info_Elements.Headers.Element_ID_Field := 0;

         when Payload_IE =>
            Payload_IE_ID : Frames.Info_Elements.Payloads.Group_ID_Field := 0;

         when Nested_Short_IE =>
            Nested_Short_IE_ID :
              Frames.Info_Elements.Nested.Short_Sub_ID_Field := 0;

         when Nested_Long_IE =>
            Nested_Long_IE_ID :
              Frames.Info_Elements.Nested.Long_Sub_ID_Field := 0;
      end case;
   end record
   with Size => 48;
   --  secIeSecurityLevelDescriptor

   for IE_Security_Level_Descriptor use
     record
       IE_Allowed_Security_Levels         at 0 range 0 .. 31;
       Header_IE_ID                       at 0 range 32 .. 39;
       Payload_IE_ID                      at 0 range 32 .. 35;
       Nested_Short_IE_ID                 at 0 range 32 .. 38;
       Nested_Long_IE_ID                  at 0 range 32 .. 35;
       IE_Type                            at 0 range 40 .. 41;
       IE_Device_Override_Security_Levels at 0 range 42 .. 42;
     end record;

   --------------------------------
   -- secSecurityLevelDescriptor --
   --------------------------------

   --  Ref. IEEE 802.15.4-2024 Table 9-16

   type IE_Security_Level_Descriptor_Count is
     range 0 .. Adabee_Mlme_Config.Sec_Max_IE_Security_Level_Descriptors;

   type IE_Security_Level_Descriptor_Array is
     array (IE_Security_Level_Descriptor_Count range <>)
     of IE_Security_Level_Descriptor;

   type Security_Level_Descriptor is record
      Frame_Types : Frame_Type_Boolean_Array := [others => False];

      Command_IDs : MAC_Command_Boolean_Array := [others => False];

      Device_Override_Security_Levels : Boolean := False;

      Allowed_Security_Levels : Allowed_Security_Levels_Array :=
        [others => [others => False]];

      IE_Security_Level_Descriptor_List_Length :
        IE_Security_Level_Descriptor_Count := 0;

      IE_Security_Level_Descriptor_List :
        IE_Security_Level_Descriptor_Array
          (1 .. IE_Security_Level_Descriptor_Count'Last) := [others => <>];
   end record;
   --  secSecurityLevelDescriptor

   ---------------------------------
   -- SecurityParameterDescriptor --
   ---------------------------------

   --  Ref. IEEE 802.15.4-2024 Table 8-2

   type Security_Parameter_Descriptor
     (Security_Level : AdaBee.MAC.Frames.Headers.Security_Level_Field := None)
   is record
      case Security_Level is
         when None =>
            null;

         when others =>
            Key_ID : AdaBee.MAC.Frames.Headers.Variant_Key_ID :=
              (others => <>);
      end case;
   end record
   with Predicate => Security_Level /= Reserved;

end AdaBee.MAC.MLME.Security_Types;
