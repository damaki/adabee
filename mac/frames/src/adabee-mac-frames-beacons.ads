--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0
--
with Ada.Unchecked_Conversion;
with System;

with AdaBee.MAC.Frames.Headers;
with AdaBee.MAC.Frames.Info_Elements.Headers;

--  This package provides definitions and subprograms for dealing with
--  Beacon frames, particularly for legacy Beacon frames (frame version 0b00 or
--  0b01) where the PAN information is stored in the first part of the Frame
--  Payload field.

package AdaBee.MAC.Frames.Beacons
  with Elaborate_Body, SPARK_Mode, Always_Terminates
is
   use type AdaBee.MAC.Frames.Headers.Short_Address_Field;

   Min_Legacy_Beacon_Frame_Payload_Length : constant := 4;
   --  Minimum possible length, in bytes, of a legacy (frame version 0b00 or
   --  0b01) Beacon's Frame Payload field to hold the superframe spec,
   --  GTS info, and pending addresses.

   ------------------------------
   -- Superframe Specification --
   ------------------------------

   --  Ref. 7.3.1.4 of IEEE 802.15.4-2024

   subtype Superframe_Specification_Field is
     AdaBee.MAC.Frames.Info_Elements.Headers.Superframe_Specification_Field;

   Superframe_Specification_Length : constant := 2;
   --  Length of the Superframe Specification field in bytes

   function To_Bytes is new
     Ada.Unchecked_Conversion
       (Source => Superframe_Specification_Field,
        Target => Byte_Array_2);

   function From_Bytes is new
     Ada.Unchecked_Conversion
       (Source => Byte_Array_2,
        Target => Superframe_Specification_Field);

   --------------
   -- GTS Info --
   --------------

   --  Ref. 7.3.1.5 of IEEE 802.15.4-2024

   --  GTS Specification Field

   type GTS_Descriptor_Count_Field is range 0 .. 7 with Size => 3;

   type GTS_Specification_Field is record
      GTS_Descriptor_Count : GTS_Descriptor_Count_Field;
      Reserved             : Bits_4;
      GTS_Permit           : Boolean;
   end record
   with
     Size                 => 8,
     Alignment            => 1,
     Bit_Order            => System.Low_Order_First,
     Scalar_Storage_Order => System.Low_Order_First;

   for GTS_Specification_Field use
     record
       GTS_Descriptor_Count at 0 range 0 .. 2;
       Reserved             at 0 range 3 .. 6;
       GTS_Permit           at 0 range 7 .. 7;
     end record;

   --  GTS Directions Field

   type GTS_Direction_Kind is (Transmit, Receive) with Size => 1;
   for GTS_Direction_Kind use (Transmit => 0, Receive => 1);

   type GTS_Directions_Array is
     array (GTS_Descriptor_Count_Field range 1 .. 7) of GTS_Direction_Kind
   with Pack, Size => 7;

   type GTS_Directions_Field is record
      GTS_Directions : GTS_Directions_Array;
      Reserved       : Bit;
   end record
   with
     Size                 => 8,
     Alignment            => 1,
     Bit_Order            => System.Low_Order_First,
     Scalar_Storage_Order => System.Low_Order_First;

   for GTS_Directions_Field use
     record
       GTS_Directions at 0 range 0 .. 6;
       Reserved       at 0 range 7 .. 7;
     end record;

   --  GTS List Field

   type GTS_Descriptor_Field is record
      Device_Short_Addr : Headers.Short_Address_Field;
      GTS_Starting_Slot : Slot_Number;
      GTS_Length        : Slot_Number;
   end record
   with
     Size                 => 24,
     Alignment            => 1,
     Bit_Order            => System.Low_Order_First,
     Scalar_Storage_Order => System.Low_Order_First;

   for GTS_Descriptor_Field use
     record
       Device_Short_Addr at 0 range 0 .. 15;
       GTS_Starting_Slot at 0 range 16 .. 19;
       GTS_Length        at 0 range 20 .. 23;
     end record;

   GTS_Descriptor_Length : constant := 3;
   --  Length of a GTS Descriptor field, in bytes

   type GTS_Descriptor_Array is
     array (GTS_Descriptor_Count_Field) of GTS_Descriptor_Field;

   --  Variant GTS descriptor

   type GTS_Info_Field is record
      GTS_Spec       : GTS_Specification_Field;
      GTS_Directions : GTS_Directions_Array;
      GTS_List       : GTS_Descriptor_Array;
   end record;

   function GTS_Info_Encoded_Length
     (GTS_Descriptor_Count : GTS_Descriptor_Count_Field) return Positive
   is (case GTS_Descriptor_Count is
         when 0      => 1,
         when others => 2 + (Positive (GTS_Descriptor_Count) * 3));
   --  Calculates the length of a GTS info field, in bytes.
   --
   --  This length includes the GTS specification, GTS directions, and
   --  GTS list fields. The length of the GTS list part is determined from
   --  the GTS descriptor count in the GTS specification part.

   function To_Bytes is new
     Ada.Unchecked_Conversion
       (Source => GTS_Specification_Field,
        Target => Bits_8);

   function From_Bytes is new
     Ada.Unchecked_Conversion
       (Source => Bits_8,
        Target => GTS_Specification_Field);

   function To_Bytes is new
     Ada.Unchecked_Conversion
       (Source => GTS_Directions_Field,
        Target => Bits_8);

   function From_Bytes is new
     Ada.Unchecked_Conversion
       (Source => Bits_8,
        Target => GTS_Directions_Field);

   function To_Bytes is new
     Ada.Unchecked_Conversion
       (Source => GTS_Descriptor_Field,
        Target => Byte_Array_3);

   function From_Bytes is new
     Ada.Unchecked_Conversion
       (Source => Byte_Array_3_Aligned_2,
        Target => GTS_Descriptor_Field);

   function From_Bytes (Bytes : Byte_Array_3) return GTS_Descriptor_Field
   is (From_Bytes (Byte_Array_3_Aligned_2 (Bytes)));

   procedure Encode_GTS_Info_Field
     (GTS_Info : GTS_Info_Field; Buffer : out Byte_Array)
   with
     Global                 => null,
     Relaxed_Initialization => Buffer,
     Pre                    =>
       Buffer'Length
       >= GTS_Info_Encoded_Length (GTS_Info.GTS_Spec.GTS_Descriptor_Count),
     Post                   =>
       Buffer
         (Buffer'First
          ..
            Buffer'First
            + (GTS_Info_Encoded_Length (GTS_Info.GTS_Spec.GTS_Descriptor_Count)
               - 1))'Initialized;
   --  Write a GTS info field to a buffer
   --
   --  @param GTS_Info The GTS info field to write.
   --  @param Buffer The buffer to write to.

   -----------------------------------
   -- Pending Address Specification --
   -----------------------------------

   --  Ref. IEEE 802.15.4-2024 Section 7.3.1.6

   type Pending_Address_Count is range 0 .. 7 with Size => 3;

   type Pending_Address_Spec_Field is record
      Nb_Pending_Short_Addrs    : Pending_Address_Count := 0;
      Reserved_1                : Bit := 0;
      Nb_Pending_Extended_Addrs : Pending_Address_Count := 0;
      Reserved_2                : Bit := 0;
   end record
   with
     Size                 => 8,
     Alignment            => 1,
     Bit_Order            => System.Low_Order_First,
     Scalar_Storage_Order => System.Low_Order_First;

   for Pending_Address_Spec_Field use
     record
       Nb_Pending_Short_Addrs    at 0 range 0 .. 2;
       Reserved_1                at 0 range 3 .. 3;
       Nb_Pending_Extended_Addrs at 0 range 4 .. 6;
       Reserved_2                at 0 range 7 .. 7;
     end record;

   subtype Pending_Address_Index is Pending_Address_Count range 1 .. 7;

   type Pending_Short_Address_List is
     array (Pending_Address_Index range <>) of Headers.Short_Address_Field;

   type Pending_Extended_Address_List is
     array (Pending_Address_Index range <>) of Headers.Extended_Address_Field;

   function Pending_Address_List_Length_In_Range
     (Short_Addresses    : Pending_Short_Address_List;
      Extended_Addresses : Pending_Extended_Address_List) return Boolean
   is (Short_Addresses'Length + Extended_Addresses'Length
       in Pending_Address_Count);
   --  Checks that the length of the short + extended address lists does
   --  not exceed 7.
   --
   --  Ref. IEEE 802.15.4-2024 Section 7.3.1.6 states:
   --  If the coordinator is able to store more than seven transactions, it
   --  shall indicate them in its beacon on a first-come-first-served basis,
   --  ensuring that the Beacon frame contains at most seven addresses.

   function Pending_Address_Encoded_Length
     (Num_Short_Addresses    : Pending_Address_Count;
      Num_Extended_Addresses : Pending_Address_Count) return Positive
   is (1
       + (Natural (Num_Short_Addresses) * 2)
       + (Natural (Num_Extended_Addresses) * 8));
   --  Calculate the length (in bytes) of a pending address field given an
   --  address list.

   function To_Bytes is new
     Ada.Unchecked_Conversion
       (Source => Pending_Address_Spec_Field,
        Target => Bits_8);

   function From_Bytes is new
     Ada.Unchecked_Conversion
       (Source => Bits_8,
        Target => Pending_Address_Spec_Field);

   procedure Encode_Pending_Address_Field
     (Buffer             : out Byte_Array;
      Short_Addresses    : Pending_Short_Address_List;
      Extended_Addresses : Pending_Extended_Address_List)
   with
     Global                 => null,
     Relaxed_Initialization => Buffer,
     Pre                    =>
       Buffer'Length
       >= Pending_Address_Encoded_Length
            (Short_Addresses'Length, Extended_Addresses'Length)

       and then (if Short_Addresses'Length > 0 then Short_Addresses'First = 1)
       and then
         (if Extended_Addresses'Length > 0 then Extended_Addresses'First = 1)

       and then
         Pending_Address_List_Length_In_Range
           (Short_Addresses, Extended_Addresses)

       --  IEEE 802.15.4-2024 Section 7.3.1.6 states:
       --  "The address list shall not contain the broadcast short address."
       and then
         (for all Addr of Short_Addresses =>
            Addr /= AdaBee.MAC.Frames.Headers.Broadcast_Short_Address),
     Post                   =>
       Buffer
         (Buffer'First
          ..
            Buffer'First
            + (Pending_Address_Encoded_Length
                 (Short_Addresses'Length, Extended_Addresses'Length)
               - 1))'Initialized;

   -------------------------------------------
   -- Formal Model for Legacy Beacon Frames --
   -------------------------------------------

   --  This models the content of the Frame Payload field for legacy beacons
   --  (frame version 0b00 or 0b01), where the superframe spec, GTS spec, and
   --  pending address fields occupy the first part of the Frame Payload field.

   package Legacy_Formal_Model
     with Ghost
   is

      use all type AdaBee.MAC.Frames.Headers.Frame_Type_Field;
      use all type AdaBee.MAC.Frames.Headers.Frame_Version_Field;

      ---------------------
      -- Superframe Spec --
      ---------------------

      --  The Superframe Specification is the first field in the Frame Payload,
      --  and is always a fixed size (2 bytes). It is a mandatory field.
      --
      --  Ref. IEEE 802.15.4-2024 Section 7.3.1.4

      function Get_Superframe_Spec_Offset_In_Frame_Payload return Natural
      is (0);

      function Superframe_Spec_Valid
        (Frame_Payload : Byte_Array) return Boolean
      is (Frame_Payload'Length >= Superframe_Specification_Length);

      --------------
      -- GTS Info --
      --------------

      --  The GTS Info field is located immediately after the Superframe
      --  Specification field, and is variable-length depending on the number
      --  of GTS descriptors. It is a mandatory field.
      --
      --  Ref. IEEE 802.15.4-2024 Section 7.3.1.5

      function Get_GTS_Info_Offset_In_Frame_Payload return Natural
      is (Get_Superframe_Spec_Offset_In_Frame_Payload
          + Superframe_Specification_Length);

      function Get_GTS_Spec
        (Frame_Payload : Byte_Array) return GTS_Specification_Field
      is (From_Bytes
            (Frame_Payload
               (Frame_Payload'First + Get_GTS_Info_Offset_In_Frame_Payload)))
      with
        Pre =>
          Superframe_Spec_Valid (Frame_Payload)
          and then Frame_Payload'Length > Superframe_Specification_Length;

      function Get_GTS_Info_Length (Frame_Payload : Byte_Array) return Natural
      is (declare
            GTS_Spec              : constant GTS_Specification_Field :=
              Get_GTS_Spec (Frame_Payload);
            GTS_Directions_Length : constant Natural :=
              (if GTS_Spec.GTS_Descriptor_Count > 0 then 1 else 0);
            GTS_List_Length       : constant Natural :=
              (Natural (GTS_Spec.GTS_Descriptor_Count)
               * GTS_Descriptor_Length);
          begin
            1 + GTS_Directions_Length + GTS_List_Length)
      with
        Pre =>
          Superframe_Spec_Valid (Frame_Payload)
          and then Frame_Payload'Length > Superframe_Specification_Length;

      function GTS_Info_Valid (Frame_Payload : Byte_Array) return Boolean
      is (Frame_Payload'Length > Superframe_Specification_Length
          and then
            Frame_Payload'Length
            >= Superframe_Specification_Length
               + Get_GTS_Info_Length (Frame_Payload));

      -----------------------
      -- Pending Addresses --
      -----------------------

      --  The Pending Address field is located immediately after the GTS Info
      --  field, and is variable-length depending on the number of pending
      --  addresses. It is a mandatory field.
      --
      --  Ref. IEEE 802.15.4-2024 Section 7.3.1.6

      function Get_Pending_Addresses_Offset_In_Frame_Payload
        (Frame_Payload : Byte_Array) return Natural
      is (Get_GTS_Info_Offset_In_Frame_Payload
          + Get_GTS_Info_Length (Frame_Payload))
      with Pre => GTS_Info_Valid (Frame_Payload);

      function Get_Pending_Address_Spec
        (Frame_Payload : Byte_Array) return Pending_Address_Spec_Field
      is (From_Bytes
            (Frame_Payload
               (Frame_Payload'First
                + Get_Pending_Addresses_Offset_In_Frame_Payload
                    (Frame_Payload))))
      with
        Pre =>
          GTS_Info_Valid (Frame_Payload)
          and then
            Frame_Payload'Length
            > Superframe_Specification_Length
              + Get_GTS_Info_Length (Frame_Payload);

      function Get_Pending_Addresses_Length
        (Frame_Payload : Byte_Array) return Positive
      is (declare
            Pending_Addr_Spec : constant Pending_Address_Spec_Field :=
              Get_Pending_Address_Spec (Frame_Payload);
          begin
            1
            + (2 * Natural (Pending_Addr_Spec.Nb_Pending_Short_Addrs))
            + (8 * Natural (Pending_Addr_Spec.Nb_Pending_Extended_Addrs)))
      with
        Pre =>
          GTS_Info_Valid (Frame_Payload)
          and then
            Frame_Payload'Length
            > Superframe_Specification_Length
              + Get_GTS_Info_Length (Frame_Payload);

      function Pending_Addresses_Valid
        (Frame_Payload : Byte_Array) return Boolean
      is (GTS_Info_Valid (Frame_Payload)
          and then
            Frame_Payload'Length
            > Superframe_Specification_Length
              + Get_GTS_Info_Length (Frame_Payload)
          and then
            Frame_Payload'Length
            >= Superframe_Specification_Length
               + Get_GTS_Info_Length (Frame_Payload)
               + Get_Pending_Addresses_Length (Frame_Payload));

      --------------------
      -- Beacon Payload --
      --------------------

      --  The Beacon Payload field occupies any remaining space in the Frame
      --  Payload field, after the Superframe Specification, GTS Info, and
      --  Pending Address fields. It is an optional field, so its length
      --  may be zero.
      --
      --  Ref. IEEE 802.15.4-2024 Section 7.3.1.7

      function Get_Beacon_Payload_Offset_In_Frame_Payload
        (Frame_Payload : Byte_Array) return Natural
      is (Get_Pending_Addresses_Offset_In_Frame_Payload (Frame_Payload)
          + Get_Pending_Addresses_Length (Frame_Payload))
      with Pre => Pending_Addresses_Valid (Frame_Payload);

      function Get_Beacon_Payload_Length
        (Frame_Payload : Byte_Array) return Natural
      is (Frame_Payload'Length
          - (Superframe_Specification_Length
             + Get_GTS_Info_Length (Frame_Payload)
             + Get_Pending_Addresses_Length (Frame_Payload)))
      with Pre => Pending_Addresses_Valid (Frame_Payload);

      function Is_Beacon_Payload_Present
        (Frame_Payload : Byte_Array) return Boolean
      is (Get_Beacon_Payload_Length (Frame_Payload) > 0)
      with Pre => Pending_Addresses_Valid (Frame_Payload);

      --------------
      -- Validity --
      --------------

      --  The Frame Payload field of a legacy Beacon frame is valid if and only
      --  if the mandatory fields are all present in the frame (Superframe
      --  Specification, GTS Info, and Pending Address fields).

      function Is_Valid_Legacy_Beacon_Frame_Payload
        (Frame_Payload : Byte_Array) return Boolean
      renames Pending_Addresses_Valid;

   end Legacy_Formal_Model;

   --------------------
   -- Beacon Payload --
   --------------------

   procedure Get_Legacy_Beacon_Payload_Range
     (Frame_Payload        : Byte_Array;
      Beacon_Payload_First : out Positive;
      Beacon_Payload_Last  : out Natural)
   with
     Post =>
       (if Beacon_Payload_First <= Beacon_Payload_Last
        then
          Legacy_Formal_Model.Is_Valid_Legacy_Beacon_Frame_Payload
            (Frame_Payload)
          and then Beacon_Payload_First in Frame_Payload'Range
          and then Beacon_Payload_Last in Frame_Payload'Range
          and then
            Beacon_Payload_First
            = Frame_Payload'First
              + Legacy_Formal_Model.Get_Beacon_Payload_Offset_In_Frame_Payload
                  (Frame_Payload)
          and then Beacon_Payload_Last = Frame_Payload'Last
          and then
            (Beacon_Payload_Last - Beacon_Payload_First) + 1
            = Legacy_Formal_Model.Get_Beacon_Payload_Length (Frame_Payload)

        else
          not Legacy_Formal_Model.Is_Valid_Legacy_Beacon_Frame_Payload
                (Frame_Payload)
          or else
            not Legacy_Formal_Model.Is_Beacon_Payload_Present (Frame_Payload));
   --  Parses the Frame Payload field of a legacy Beacon frame to determine the
   --  position of the Beacon Payload sub-field.
   --
   --  This procedure is only applicable for legacy Beacon frames, i.e. Beacons
   --  that use frame version IEEE_802_15_4_2003 or IEEE_802_15_4_2006.
   --
   --  Ref. IEEE 802.15.4-2024 Section 7.3.1

   ---------------------
   -- Beacon Decoders --
   ---------------------

   procedure Decode_GTS_Info_Field
     (Buffer   : Byte_Array;
      GTS_Info : out GTS_Info_Field;
      Length   : out Natural;
      Result   : out Status_Code)
   with
     Global                 => null,
     Relaxed_Initialization => GTS_Info,
     Post                   =>
       Result in Success | Limit_Reached

       --  Result is set to Success if and only if Buffer is large enough to
       --  contain the entire variable-length GTS Info field.
       and then
         (Result = Success)
         = (Buffer'Length > 0
            and then
              (declare
                 GTS_Spec : constant GTS_Specification_Field :=
                   From_Bytes (Buffer (Buffer'First));
               begin
                 (if GTS_Spec.GTS_Descriptor_Count > 0
                  then
                    Buffer'Length
                    >= 2
                       + Natural (GTS_Spec.GTS_Descriptor_Count)
                         * GTS_Descriptor_Length)))
       and then
         (if Result = Success
          then
            Length <= Buffer'Length
            and then GTS_Info.GTS_Spec'Initialized
            and then GTS_Info.GTS_Directions'Initialized
            and then
              GTS_Info.GTS_List
                (0 .. GTS_Info.GTS_Spec.GTS_Descriptor_Count - 1)'Initialized
            and then
              Length
              = GTS_Info_Encoded_Length
                  (GTS_Info.GTS_Spec.GTS_Descriptor_Count));
   --  Read a GTS info field from a byte array.
   --
   --  @param Buffer The buffer containing the GTS info field to read.
   --  @param GTS_Info The decoded GTS info data is written here. This is only
   --    initialized if Result = Success.
   --  @param Length The number of bytes that were read from Buffer.
   --  @param Result Success if the GTS info field was successfully read,
   --    or Limit_Reached if the decoded GTS descriptor count indicates that
   --    the GTS list is larger than the Buffer.

   procedure Decode_Pending_Address_Field
     (Buffer             : Byte_Array;
      Length             : out Natural;
      Status             : out Status_Code;
      Spec               : out Pending_Address_Spec_Field;
      Short_Addresses    : out Pending_Short_Address_List;
      Extended_Addresses : out Pending_Extended_Address_List)
   with
     Relaxed_Initialization => (Spec, Short_Addresses, Extended_Addresses),
     Global                 => null,
     Pre                    =>
       Short_Addresses'First = Pending_Address_Index'First
       and then Short_Addresses'Last = Pending_Address_Index'Last
       and then Extended_Addresses'First = Pending_Address_Index'First
       and then Extended_Addresses'Last = Pending_Address_Index'Last,
     Post                   =>
       (Status = Success)
       = (Buffer'Length > 0
          and then
            (declare
               Spec : constant Pending_Address_Spec_Field :=
                 From_Bytes (Buffer (Buffer'First));
             begin
               Buffer'Length
               >= 1
                  + (2 * Natural (Spec.Nb_Pending_Short_Addrs))
                  + (8 * (Natural (Spec.Nb_Pending_Extended_Addrs)))))
       and then
         (if Status = Success
          then
            Spec'Initialized
            and then Short_Addresses'Initialized
            and then Extended_Addresses'Initialized
            and then Spec = From_Bytes (Buffer (Buffer'First))
            and then
              Length
              = Pending_Address_Encoded_Length
                  (Spec.Nb_Pending_Short_Addrs, Spec.Nb_Pending_Extended_Addrs)
            and then Length <= Buffer'Length);

   procedure Decode_Legacy_Beacon_Info
     (Frame_Payload              : Byte_Array;
      Superframe_Spec            : out Superframe_Specification_Field;
      GTS_Spec                   : out GTS_Specification_Field;
      Pending_Address_Spec       : out Pending_Address_Spec_Field;
      Pending_Short_Addresses    : out Pending_Short_Address_List;
      Pending_Extended_Addresses : out Pending_Extended_Address_List;
      Beacon_Payload_First       : out Positive;
      Beacon_Payload_Last        : out Natural;
      Result                     : out Status_Code)
   with
     Relaxed_Initialization =>
       (Superframe_Spec,
        GTS_Spec,
        Pending_Address_Spec,
        Pending_Short_Addresses,
        Pending_Extended_Addresses),
     Pre                    =>
       Pending_Short_Addresses'First = Pending_Address_Index'First
       and then Pending_Short_Addresses'Last = Pending_Address_Index'Last
       and then Pending_Extended_Addresses'First = Pending_Address_Index'First
       and then Pending_Extended_Addresses'Last = Pending_Address_Index'Last,
     Post                   =>
       (Result = Success)
       = Legacy_Formal_Model.Is_Valid_Legacy_Beacon_Frame_Payload
           (Frame_Payload)
       and then
         (if Result = Success
          then
            Superframe_Spec'Initialized
            and then GTS_Spec'Initialized
            and then Pending_Address_Spec'Initialized
            and then Pending_Short_Addresses'Initialized
            and then Pending_Extended_Addresses'Initialized
            and then
              Frame_Payload'Length >= Min_Legacy_Beacon_Frame_Payload_Length
            and then
              (Beacon_Payload_First <= Beacon_Payload_Last)
              = Legacy_Formal_Model.Is_Beacon_Payload_Present (Frame_Payload))
       and then
         (if Beacon_Payload_First <= Beacon_Payload_Last
          then
            Beacon_Payload_First in Frame_Payload'Range
            and then Beacon_Payload_Last in Frame_Payload'Range
            and then
              Beacon_Payload_First
              = Frame_Payload'First
                + Legacy_Formal_Model
                    .Get_Beacon_Payload_Offset_In_Frame_Payload (Frame_Payload)
            and then Beacon_Payload_Last = Frame_Payload'Last
            and then
              (Beacon_Payload_Last - Beacon_Payload_First) + 1
              = Legacy_Formal_Model.Get_Beacon_Payload_Length (Frame_Payload));
   --  Decode the beacon information from the Frame Payload field of a legacy
   --  Beacon frame (frame version 0b00 or 0b01).
   --
   --  Frame_Payload is the slice of the received Beacon frame that contains
   --  the Frame Payload field.

end AdaBee.MAC.Frames.Beacons;
