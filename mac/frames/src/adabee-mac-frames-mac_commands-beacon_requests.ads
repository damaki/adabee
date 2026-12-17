--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

with AdaBee.MAC.Frames.Headers;
with AdaBee.MAC.Frames.Headers.Decoder_Model;

package AdaBee.MAC.Frames.MAC_Commands.Beacon_Requests
  with SPARK_Mode, Always_Terminates
is

   use type AdaBee.MAC.Frames.Headers.Variant_Sequence_Number;
   use type AdaBee.MAC.Frames.Headers.Variant_Address;
   use all type AdaBee.MAC.Frames.Headers.Ack_Required_Field;
   use all type AdaBee.MAC.Frames.Headers.Seq_Number_Suppression_Field;
   use all type AdaBee.MAC.Frames.Headers.Address_Mode_Field;
   use all type AdaBee.MAC.Frames.Headers.Frame_Pending_Field;
   use all type AdaBee.MAC.Frames.Headers.Frame_Type_Field;
   use all type AdaBee.MAC.Frames.Headers.Frame_Version_Field;
   use all type AdaBee.MAC.Frames.Headers.Security_Enabled_Field;

   Beacon_Request_Frame_Length : constant := 10;
   --  Length of the Beacon Request frame in bytes

   procedure Build_Beacon_Request
     (Frame : out Byte_Array; Sequence_Number : Bits_8)
   with
     Relaxed_Initialization => Frame,
     Global                 => null,
     Pre                    => Frame'Length = Beacon_Request_Frame_Length,
     Post                   =>
       Frame'Initialized
       and then Headers.Decoder_Model.Is_MHR_Valid (Frame)
       and then Headers.Decoder_Model.Get_Frame_Type (Frame) = MAC_Command
       and then
         Headers.Decoder_Model.Get_Frame_Version (Frame) = IEEE_802_15_4_2003

       and then
         Headers.Decoder_Model.Get_Sequence_Number (Frame)
         = (Suppression => Not_Suppressed, Number => Sequence_Number)

       --  The Frame Pending field shall be set to zero
       --  Ref. IEEE 802.15.4-2024 Section 7.5.2
       and then Headers.Decoder_Model.Get_Frame_Pending (Frame) = Not_Pending

       --  The AR field and Security Enabled field shall also be set to zero.
       --  Ref. IEEE 802.15.4-2024 Section 7.5.2
       and then Headers.Decoder_Model.Get_Ack_Required (Frame) = Not_Required
       and then Headers.Decoder_Model.Get_Security_Enabled (Frame) = Disabled

       --  The Destination Addressing Mode field shall be set to indicate short
       --  addressing, and the Destination Address field shall contain the
       --  broadcast short address.
       --  Ref. IEEE 802.15.4-2024 Section 7.5.2
       and then
         Headers.Decoder_Model.Get_Destination_Address (Frame)
         = (Mode => Short, Short_Address => Headers.Broadcast_Short_Address)

       --  The Source Addressing Mode field shall be set to indicate that the
       --  source addressing information is not present.
       --  Ref. IEEE 802.15.4-2024 Section 7.5.2
       and then
         Headers.Decoder_Model.Get_Source_Address (Frame)
         = (Mode => Not_Present)

       --  The Beacon Request command has no content field
       --  (the frame payload consists solely of the Beacon Request command)
       --  Ref. IEEE 802.15.4-2024 Section 7.5.2
       and then Headers.Decoder_Model.Get_Frame_Payload_Length (Frame) = 1
       and then
         Frame
           (Frame'First
            + Headers.Decoder_Model.Get_Frame_Payload_Offset (Frame))
         = MAC_Commands.Beacon_Request;
   --  Builds a Beacon Request MAC command frame as described in
   --  IEEE 802.15.4-2024 Section 7.5.2.
   --
   --  The FCS field is set to a placeholder value, as it is computed by the
   --  PHY during transmission.

end AdaBee.MAC.Frames.MAC_Commands.Beacon_Requests;
