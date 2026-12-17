--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

package body AdaBee.MAC.Frames.MAC_Commands.Beacon_Requests
  with SPARK_Mode
is

   --------------------------
   -- Build_Beacon_Request --
   --------------------------

   procedure Build_Beacon_Request
     (Frame : out Byte_Array; Sequence_Number : Bits_8)
   is
      use all type AdaBee.MAC.Frames.Headers.IE_Present_Field;
      use all type AdaBee.MAC.Frames.Headers.PAN_ID_Compression_Field;
   begin
      --  Frame Control Field
      Frame (Frame'First .. Frame'First + 1) :=
        Headers.To_Bytes
          (Headers.Frame_Control_Field'
             (Frame_Type         => MAC_Command,
              Security_Enabled   => Disabled,
              Frame_Pending      => Not_Pending,
              AR                 => Not_Required,
              PAN_ID_Compression => Not_Compressed,
              Reserved           => 0,
              SN_Suppression     => Not_Suppressed,
              IE_Present         => Not_Present,
              Dest_Address_Mode  => Short,
              Frame_Version      => IEEE_802_15_4_2003,
              Src_Address_Mode   => Not_Present));

      --  Sequence Number field
      Frame (Frame'First + 2) := Sequence_Number;

      --  Destination PAN ID
      Frame (Frame'First + 3 .. Frame'First + 4) :=
        Headers.To_Bytes (Headers.Broadcast_PAN_ID);

      --  Destination Address
      Frame (Frame'First + 5 .. Frame'First + 6) :=
        Headers.To_Bytes (Headers.Broadcast_Short_Address);

      --  MAC command
      Frame (Frame'First + 7) := MAC_Commands.Beacon_Request;

      --  FCS (placeholder value - computed by the PHY during transmission)
      Frame (Frame'First + 8) := 0;
      Frame (Frame'First + 9) := 0;
   end Build_Beacon_Request;

end AdaBee.MAC.Frames.MAC_Commands.Beacon_Requests;
