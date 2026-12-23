--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0
--
with Ada.Text_IO;
with Interfaces;

with AdaBee;
with AdaBee.MAC.Frames.Headers;

package body Scan_Output
  with SPARK_Mode
is
   use Interfaces;

   procedure Print_Bytes (Buffer : AdaBee.Byte_Array);

   -----------------
   -- Print_Bytes --
   -----------------

   procedure Print_Bytes (Buffer : AdaBee.Byte_Array) is
      --!format off
      Hex_Digits : constant array (Unsigned_8 range 0 .. 15) of Character :=
        ['0', '1', '2', '3', '4', '5', '6', '7',
         '8', '9', 'A', 'B', 'C', 'D', 'E', 'F'];
      --!format on
   begin
      for Byte of Buffer loop
         Ada.Text_IO.Put (Hex_Digits (Shift_Right (Byte, 4)));
         Ada.Text_IO.Put (Hex_Digits (Byte and 16#0F#));
      end loop;
   end Print_Bytes;

   --------------------
   -- Print_SCAN_Cfm --
   --------------------

   procedure Print_SCAN_Cfm
     (Confirm : AdaBee.MAC.MLME.SAP.MLME_Confirm_Type; Indent : String)
   is
      Descriptor_Indent : constant String := Indent & "    ";
   begin
      Ada.Text_IO.Put (Indent);
      Ada.Text_IO.Put ("Scan_Type: ");
      Ada.Text_IO.Put_Line (Confirm.SCAN.Scan_Type'Image);

      Ada.Text_IO.Put (Indent);
      Ada.Text_IO.Put ("Status: ");
      Ada.Text_IO.Put_Line (Confirm.SCAN.Status'Image);

      Ada.Text_IO.Put (Indent);
      Ada.Text_IO.Put ("Unscanned_Channels:");
      for Ch in Confirm.SCAN.Unscanned_Channels'Range loop
         if Confirm.SCAN.Unscanned_Channels (Ch) then
            Ada.Text_IO.Put (Ch'Image);
         end if;
      end loop;
      Ada.Text_IO.New_Line;

      Ada.Text_IO.Put (Indent);
      Ada.Text_IO.Put ("Nb_PAN_Descriptors:");
      Ada.Text_IO.Put_Line (Confirm.SCAN.Nb_PAN_Descriptors'Image);

      Ada.Text_IO.Put (Indent);
      Ada.Text_IO.Put_Line ("PAN Descriptor List:");

      for Desc of
        Confirm.SCAN.PAN_Descriptor_List (1 .. Confirm.SCAN.Nb_PAN_Descriptors)
      loop
         Ada.Text_IO.Put (Indent);
         Ada.Text_IO.Put_Line ("  PAN Descriptor:");
         Scan_Output.Print_Basic_PAN_Descriptor
           (PAN_Descriptor => Desc, Indent => Descriptor_Indent);
      end loop;
   end Print_SCAN_Cfm;

   --------------------------------
   -- Print_Basic_PAN_Descriptor --
   --------------------------------

   procedure Print_Basic_PAN_Descriptor
     (PAN_Descriptor : AdaBee.MAC.MLME.SAP.Basic_PAN_Descriptor_Type;
      Indent         : String)
   is
      use all type AdaBee.MAC.Frames.Headers.Address_Mode_Field;
      use all type AdaBee.MAC.MLME.SAP.Beacon_Type_Kind;
   begin
      Ada.Text_IO.Put (Indent);
      Ada.Text_IO.Put ("Beacon_Type: ");
      Ada.Text_IO.Put_Line (PAN_Descriptor.Beacon_Type'Image);

      Ada.Text_IO.Put (Indent);
      Ada.Text_IO.Put ("Coord_PAN_ID:");
      Ada.Text_IO.Put_Line (PAN_Descriptor.Coord_PAN_ID'Image);

      Ada.Text_IO.Put (Indent);
      Ada.Text_IO.Put ("Coord_Address:");
      case PAN_Descriptor.Coord_Address.Mode is
         when Not_Present =>
            Ada.Text_IO.Put_Line (" (none)");

         when Short       =>
            Ada.Text_IO.Put (PAN_Descriptor.Coord_Address.Short_Address'Image);
            Ada.Text_IO.Put_Line (" (short)");

         when Extended    =>
            Ada.Text_IO.Put
              (PAN_Descriptor.Coord_Address.Extended_Address'Image);
            Ada.Text_IO.Put_Line (" (extended)");
      end case;

      Ada.Text_IO.Put (Indent);
      Ada.Text_IO.Put ("Channel_Number:");
      Ada.Text_IO.Put_Line (PAN_Descriptor.Channel_Number'Image);

      Ada.Text_IO.Put (Indent);
      Ada.Text_IO.Put ("Link_Quality:");
      Ada.Text_IO.Put_Line (PAN_Descriptor.Link_Quality'Image);

      Ada.Text_IO.Put (Indent);
      Ada.Text_IO.Put ("RSSI: ");
      Ada.Text_IO.Put_Line (PAN_Descriptor.RSSI'Image);

      Ada.Text_IO.Put (Indent);
      Ada.Text_IO.Put ("Timestamp:");
      Ada.Text_IO.Put_Line (PAN_Descriptor.Timestamp'Image);

      Ada.Text_IO.Put (Indent);
      Ada.Text_IO.Put ("Security_Status: ");
      Ada.Text_IO.Put_Line (PAN_Descriptor.Security_Status'Image);

      if PAN_Descriptor.Beacon_Type = Beacon then
         Ada.Text_IO.Put (Indent);
         Ada.Text_IO.Put_Line ("Superframe_Spec:");

         Ada.Text_IO.Put (Indent);
         Ada.Text_IO.Put ("  Beacon_Order:");
         Ada.Text_IO.Put_Line
           (PAN_Descriptor.Superframe_Spec.Beacon_Order'Image);

         Ada.Text_IO.Put (Indent);
         Ada.Text_IO.Put ("  Superframe_Order:");
         Ada.Text_IO.Put_Line
           (PAN_Descriptor.Superframe_Spec.Superframe_Order'Image);

         Ada.Text_IO.Put (Indent);
         Ada.Text_IO.Put ("  Final_CAP_Slot:");
         Ada.Text_IO.Put_Line
           (PAN_Descriptor.Superframe_Spec.Final_CAP_Slot'Image);

         Ada.Text_IO.Put (Indent);
         Ada.Text_IO.Put ("  BLE: ");
         Ada.Text_IO.Put_Line (PAN_Descriptor.Superframe_Spec.BLE'Image);

         Ada.Text_IO.Put (Indent);
         Ada.Text_IO.Put ("  PAN_Coordinator: ");
         Ada.Text_IO.Put_Line
           (PAN_Descriptor.Superframe_Spec.PAN_Coordinator'Image);

         Ada.Text_IO.Put (Indent);
         Ada.Text_IO.Put ("  Association_Permit: ");
         Ada.Text_IO.Put_Line
           (PAN_Descriptor.Superframe_Spec.Association_Permit'Image);

         Ada.Text_IO.Put (Indent);
         Ada.Text_IO.Put ("GTS_Permit: ");
         Ada.Text_IO.Put_Line (PAN_Descriptor.GTS_Permit'Image);
      end if;
   end Print_Basic_PAN_Descriptor;

   --------------------------
   -- Print_PAN_Descriptor --
   --------------------------

   procedure Print_PAN_Descriptor
     (PAN_Descriptor : AdaBee.MAC.MLME.SAP.PAN_Descriptor_Type;
      Indent         : String)
   is
      Pos : Positive;
   begin
      Print_Basic_PAN_Descriptor (PAN_Descriptor.PAN_Info, Indent);

      Ada.Text_IO.Put (Indent);
      Ada.Text_IO.Put ("Header IEs: ");
      if PAN_Descriptor.Header_IEs_Length = 0 then
         Ada.Text_IO.Put_Line ("(none)");
      else
         Print_Bytes
           (PAN_Descriptor.Payload (1 .. PAN_Descriptor.Header_IEs_Length));
         Ada.Text_IO.New_Line;
      end if;

      Ada.Text_IO.Put (Indent);
      Ada.Text_IO.Put ("Payload IEs: ");
      if PAN_Descriptor.Payload_IEs_Length = 0 then
         Ada.Text_IO.Put_Line ("(none)");
      else
         Pos := 1 + PAN_Descriptor.Header_IEs_Length;
         Print_Bytes
           (PAN_Descriptor.Payload
              (Pos .. Pos + (PAN_Descriptor.Payload_IEs_Length - 1)));
         Ada.Text_IO.New_Line;
      end if;

      Ada.Text_IO.Put (Indent);
      Ada.Text_IO.Put ("Beacon Payload: ");
      if PAN_Descriptor.Beacon_Payload_Length = 0 then
         Ada.Text_IO.Put_Line ("(none)");
      else
         Pos :=
           1
           + PAN_Descriptor.Header_IEs_Length
           + PAN_Descriptor.Payload_IEs_Length;
         Print_Bytes
           (PAN_Descriptor.Payload
              (Pos .. Pos + (PAN_Descriptor.Beacon_Payload_Length - 1)));
         Ada.Text_IO.New_Line;
      end if;
   end Print_PAN_Descriptor;

end Scan_Output;
