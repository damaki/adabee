--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0
--

package body AdaBee.MAC.Frames.Beacons
  with SPARK_Mode
is

   ---------------------------
   -- Encode_GTS_Info_Field --
   ---------------------------

   procedure Encode_GTS_Info_Field
     (GTS_Info : GTS_Info_Field; Buffer : out Byte_Array)
   is
      Offset : Natural;
   begin
      --  Encode the GTS specification field

      Buffer (Buffer'First) := To_Bytes (GTS_Info.GTS_Spec);

      --  The GTS directions and GTS list fields are only present when there
      --  is at least one descriptor.

      if GTS_Info.GTS_Spec.GTS_Descriptor_Count > 0 then

         --  Encode the GTS directions field

         Buffer (Buffer'First + 1) :=
           To_Bytes
             (GTS_Directions_Field'
                (GTS_Directions => GTS_Info.GTS_Directions, Reserved => 0));

         --  Encode each GTS descriptor

         Offset := 2;

         for I in 0 .. GTS_Info.GTS_Spec.GTS_Descriptor_Count - 1 loop
            Buffer (Buffer'First + Offset .. Buffer'First + Offset + 2) :=
              To_Bytes (GTS_Info.GTS_List (I));

            Offset := Offset + 3;

            pragma Loop_Invariant (Offset = 2 + (Natural (I + 1) * 3));

            pragma
              Loop_Invariant
                (Buffer
                   (Buffer'First .. Buffer'First + (Offset - 1))'Initialized);
         end loop;
      end if;
   end Encode_GTS_Info_Field;

   ---------------------------
   -- Decode_GTS_Info_Field --
   ---------------------------

   procedure Decode_GTS_Info_Field
     (Buffer   : Byte_Array;
      GTS_Info : out GTS_Info_Field;
      Length   : out Natural;
      Result   : out Status_Code)
   is
      Offset : Natural;
   begin
      --  Buffer length check

      if Buffer'Length = 0 then
         Length := 0;
         Result := Limit_Reached;

      else
         --  Decode the GTS specification field

         GTS_Info.GTS_Spec := From_Bytes (Buffer (Buffer'First));
         Length :=
           GTS_Info_Encoded_Length (GTS_Info.GTS_Spec.GTS_Descriptor_Count);

         --  The GTS directions and GTS list are only present when there is
         --  at least one GTS descriptor.

         if GTS_Info.GTS_Spec.GTS_Descriptor_Count = 0 then
            GTS_Info.GTS_Directions := [others => Transmit];
            GTS_Info.GTS_List :=
              [others =>
                 (Device_Short_Addr => 0,
                  GTS_Starting_Slot => 0,
                  GTS_Length        => 0)];

            Result := Success;

         elsif Buffer'Length < Length then
            --  The buffer is too small for the specified GTS descriptor count

            Result := Limit_Reached;

         else
            Result := Success;

            --  Decode the GTS directions field

            GTS_Info.GTS_Directions :=
              From_Bytes (Buffer (Buffer'First + 1)).GTS_Directions;

            --  Decode each GTS descriptor

            Offset := 2;

            for I in 0 .. GTS_Info.GTS_Spec.GTS_Descriptor_Count - 1 loop
               GTS_Info.GTS_List (I) :=
                 From_Bytes
                   (Buffer
                      (Buffer'First + Offset .. Buffer'First + Offset + 2));

               Offset := Offset + 3;

               pragma
                 Loop_Invariant
                   (for all J in 0 .. I => GTS_Info.GTS_List (J)'Initialized);

               pragma Loop_Invariant (Offset = 2 + (Natural (I + 1) * 3));
            end loop;
         end if;
      end if;
   end Decode_GTS_Info_Field;

   ----------------------------------
   -- Encode_Pending_Address_Field --
   ----------------------------------

   procedure Encode_Pending_Address_Field
     (Buffer             : out Byte_Array;
      Short_Addresses    : Pending_Short_Address_List;
      Extended_Addresses : Pending_Extended_Address_List)
   is
      Offset : Natural;
   begin
      --  Encode the Pending Address Specification field

      Buffer (Buffer'First) :=
        To_Bytes
          (Pending_Address_Spec_Field'
             (Nb_Pending_Short_Addrs    =>
                Pending_Address_Count (Short_Addresses'Length),
              Nb_Pending_Extended_Addrs =>
                Pending_Address_Count (Extended_Addresses'Length),
              Reserved_1                => 0,
              Reserved_2                => 0));

      Offset := 1;

      --  IEEE 802.15.4-2024 Section 7.3.1.6 states:
      --  "All pending short addresses shall appear first in the list followed
      --  by any extended addresses."

      --  Encode short addresses

      for I in Short_Addresses'Range loop
         Buffer (Buffer'First + Offset .. Buffer'First + Offset + 1) :=
           Headers.To_Bytes (Short_Addresses (I));

         Offset := Offset + 2;

         pragma Loop_Invariant (Offset = 1 + Natural (I) * 2);

         pragma
           Loop_Invariant
             (Buffer
                (Buffer'First .. Buffer'First + (Offset - 1))'Initialized);
      end loop;

      --  Encode extended addresses

      for I in Extended_Addresses'Range loop
         Buffer (Buffer'First + Offset .. Buffer'First + Offset + 7) :=
           Headers.To_Bytes (Extended_Addresses (I));

         Offset := Offset + 8;

         pragma
           Loop_Invariant
             (Offset = 1 + (Short_Addresses'Length * 2) + Natural (I) * 8);

         pragma
           Loop_Invariant
             (Buffer
                (Buffer'First .. Buffer'First + (Offset - 1))'Initialized);
      end loop;

   end Encode_Pending_Address_Field;

   ----------------------------------
   -- Decode_Pending_Address_Field --
   ----------------------------------

   procedure Decode_Pending_Address_Field
     (Buffer             : Byte_Array;
      Length             : out Natural;
      Status             : out Status_Code;
      Spec               : out Pending_Address_Spec_Field;
      Short_Addresses    : out Pending_Short_Address_List;
      Extended_Addresses : out Pending_Extended_Address_List)
   is
      Offset : Natural;
   begin
      if Buffer'Length = 0 then
         Status := Malformed_Frame;
         Length := 0;
         return;
      end if;

      Spec := From_Bytes (Buffer (Buffer'First));

      Length :=
        Pending_Address_Encoded_Length
          (Spec.Nb_Pending_Short_Addrs, Spec.Nb_Pending_Extended_Addrs);

      if Buffer'Length < Length then
         Status := Malformed_Frame;

      else
         Status := Success;
         Offset := 1;

         --  Decode short addresses

         for I in 1 .. Spec.Nb_Pending_Short_Addrs loop
            pragma Loop_Invariant (Offset = 1 + (Natural (I) - 1) * 2);
            pragma
              Loop_Invariant
                (for all J in 1 .. I - 1 => Short_Addresses (J)'Initialized);

            Short_Addresses (I) :=
              Headers.From_Bytes
                (Buffer (Buffer'First + Offset .. Buffer'First + Offset + 1));

            Offset := Offset + 2;
         end loop;

         --  Decode extended addresses

         for I in 1 .. Spec.Nb_Pending_Extended_Addrs loop
            pragma
              Loop_Invariant
                (Offset
                 = 1 + (Natural (Spec.Nb_Pending_Short_Addrs) * 2)
                   + (Natural (I) - 1) * 8);
            pragma
              Loop_Invariant
                (for all J in 1 .. I - 1 =>
                   Extended_Addresses (J)'Initialized);

            Extended_Addresses (I) :=
              Headers.From_Bytes
                (Buffer (Buffer'First + Offset .. Buffer'First + Offset + 7));

            Offset := Offset + 8;
         end loop;

         --  Ensure that pending address arrays are completely initialized

         if Spec.Nb_Pending_Short_Addrs < Pending_Address_Count'Last then
            Short_Addresses
              (Spec.Nb_Pending_Short_Addrs + 1 .. Short_Addresses'Last) :=
              [others => Headers.Invalid_Short_Address];
         end if;

         if Spec.Nb_Pending_Extended_Addrs < Pending_Address_Count'Last then
            Extended_Addresses
              (Spec.Nb_Pending_Extended_Addrs
               + 1
               .. Extended_Addresses'Last) :=
              [others => 0];
         end if;
      end if;
   end Decode_Pending_Address_Field;

   -------------------------------------
   -- Get_Legacy_Beacon_Payload_Range --
   -------------------------------------

   procedure Get_Legacy_Beacon_Payload_Range
     (Frame_Payload        : Byte_Array;
      Beacon_Payload_First : out Positive;
      Beacon_Payload_Last  : out Natural)
   is
      Pos    : Positive;
      Offset : Natural;

      GTS_Spec          : GTS_Specification_Field;
      Pending_Addr_Spec : Pending_Address_Spec_Field;

   begin
      if Frame_Payload'Length < Min_Legacy_Beacon_Frame_Payload_Length then
         Beacon_Payload_First := 1;
         Beacon_Payload_Last := 0;

      else
         --  Superframe Specification is fixed-size (2 bytes)
         Pos := Frame_Payload'First + Superframe_Specification_Length;

         --  Determine the length of the GTS Info field

         GTS_Spec := From_Bytes (Frame_Payload (Pos));

         Offset :=
           (if GTS_Spec.GTS_Descriptor_Count = 0
            then Superframe_Specification_Length + 1
            else
              Superframe_Specification_Length
              + 2 --  GTS Spec + GTS Directions
              + (Natural (GTS_Spec.GTS_Descriptor_Count)
                 * GTS_Descriptor_Length));

         --  Determine the length of the Pending Address Field

         if Offset < Frame_Payload'Length then
            Pos := Frame_Payload'First + Offset;
            Pending_Addr_Spec := From_Bytes (Frame_Payload (Pos));

            Offset :=
              Offset
              + 1
              + (Natural (Pending_Addr_Spec.Nb_Pending_Short_Addrs) * 2)
              + (Natural (Pending_Addr_Spec.Nb_Pending_Extended_Addrs) * 8);
         end if;

         --  The Beacon Payload occupies any remaining space (if any) in the
         --  Frame Payload.

         if Offset < Frame_Payload'Length then
            Beacon_Payload_First := Frame_Payload'First + Offset;
            Beacon_Payload_Last := Frame_Payload'Last;
         else
            Beacon_Payload_First := 1;
            Beacon_Payload_Last := 0;
         end if;

      end if;
   end Get_Legacy_Beacon_Payload_Range;

   -------------------------------
   -- Decode_Legacy_Beacon_Info --
   -------------------------------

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
   is
      Pos    : Integer := Frame_Payload'First;
      Length : Natural;
   begin
      if Frame_Payload'Length < Min_Legacy_Beacon_Frame_Payload_Length then
         Result := Malformed_Frame;
         Beacon_Payload_First := 1;
         Beacon_Payload_Last := 0;
         return;
      end if;

      --  Decode superframe spec

      Superframe_Spec :=
        From_Bytes
          (Frame_Payload (Pos .. Pos + (Superframe_Specification_Length - 1)));
      Pos := Pos + Superframe_Specification_Length;

      --  Decode GTS spec

      pragma
        Assert
          (Pos
           = Frame_Payload'First
             + Legacy_Formal_Model.Get_GTS_Info_Offset_In_Frame_Payload);

      GTS_Spec := From_Bytes (Frame_Payload (Pos));

      Length := GTS_Info_Encoded_Length (GTS_Spec.GTS_Descriptor_Count);

      --  Decode pending addresses

      if Frame_Payload'Length < Superframe_Specification_Length + Length + 1
      then
         Result := Malformed_Frame;
         Beacon_Payload_First := 1;
         Beacon_Payload_Last := 0;
         return;
      end if;

      Pos := Pos + Length;

      pragma
        Assert
          (Pos
           = Frame_Payload'First
             + Legacy_Formal_Model
                 .Get_Pending_Addresses_Offset_In_Frame_Payload
                    (Frame_Payload));

      Decode_Pending_Address_Field
        (Buffer             => Frame_Payload (Pos .. Frame_Payload'Last),
         Length             => Length,
         Status             => Result,
         Spec               => Pending_Address_Spec,
         Short_Addresses    => Pending_Short_Addresses,
         Extended_Addresses => Pending_Extended_Addresses);

      --  Determine position of the Beacon Payload (if present)

      if Result = Success then
         if Length = (Frame_Payload'Last - Pos) + 1 then
            Beacon_Payload_First := 1;
            Beacon_Payload_Last := 0;
         else
            Beacon_Payload_First := Pos + Length;
            Beacon_Payload_Last := Frame_Payload'Last;
         end if;
      else
         Beacon_Payload_First := 1;
         Beacon_Payload_Last := 0;
      end if;
   end Decode_Legacy_Beacon_Info;

end AdaBee.MAC.Frames.Beacons;
