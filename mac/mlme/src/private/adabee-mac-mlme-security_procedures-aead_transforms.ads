--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0
--

with AdaBee.Crypto;

--  This package implements the AEAD security operations defined in
--  IEEE 802.15.4-2024 Section 9.3 for authenticated encryption and decryption
--  of MAC frames.

private package AdaBee.MAC.MLME.Security_Procedures.AEAD_Transforms
  with SPARK_Mode, Always_Terminates
is

   use all type AdaBee.MAC.Frames.Headers.Security_Level_Field;

   procedure AEAD_Inverse_Transformation
     (Frame         : in out Byte_Array;
      MHR           : Frames.Headers.Valid_MAC_Header;
      Layout        : Frames.Layouts.Frame_Layout;
      Key           : Security_Types.Key_Holder;
      Device        : Security_Types.Device_Descriptor;
      Frame_Counter : Security_Types.Frame_Counter_Number;
      Status        : out Status_Code)
   with
     Relaxed_Initialization => Layout,
     Global                 => (In_Out => AdaBee.Crypto.Crypto_Engine),
     Pre                    =>
       Frames.Headers.Decoder_Model.Is_MHR_Valid (Frame)
       and then
         Frame'Length
         >= Frames.Headers.Encoder_Model.MHR_Length_Excluding_IEs (MHR)
       and then
         Frames.Headers.Encoder_Model.MHR_Equal_Excluding_IEs (MHR, Frame)
       and then Layout.Header_IEs_First'Initialized
       and then Layout.Header_IEs_Last'Initialized
       and then Layout.MAC_Payload_First'Initialized
       and then Layout.MAC_Payload_Last'Initialized
       and then Layout.MAC_Payload_Last_Before_MIC'Initialized
       and then
         Frames.Layouts.Formal_Model.MAC_Header_Layout_Matches_Model
           (Frame, Layout)
       and then
         Frames.Layouts.Formal_Model.MAC_Payload_Layout_Matches_Model
           (Frame, Layout)
       and then MHR.Aux_Security_Header.Security_Enabled = Enabled
       and then MHR.Aux_Security_Header.Security_Level not in None | Reserved
       and then not Key.Contains_Key_Data,
     Post                   =>
       (for all I in Frame'Range =>
          (if I not in Layout.MAC_Payload_First .. Layout.MAC_Payload_Last
           then Frame (I) = Frame'Old (I)))
       and then Frames.Headers.Decoder_Model.Is_MHR_Valid (Frame)
       and then
         Frames.Headers.Encoder_Model.MHR_Equal_Excluding_IEs (MHR, Frame)
       and then
         Frames.Layouts.Formal_Model.MAC_Header_Layout_Matches_Model
           (Frame, Layout)
       and then
         Frames.Layouts.Formal_Model.MAC_Payload_Layout_Matches_Model
           (Frame, Layout)
       and then
         Frames.Headers.Decoder_Model.Is_Header_IEs_Present (Frame)
         = Frames.Headers.Decoder_Model.Is_Header_IEs_Present (Frame'Old)
       and then
         Frames.Headers.Decoder_Model.Is_Payload_IE_Present (Frame)
         = Frames.Headers.Decoder_Model.Is_Payload_IE_Present (Frame'Old)
       and then
         (if MHR.IE_Present = Present
          then
            Frames.Info_Elements.Headers.Lists.Formal_Model.Valid_IE_List
              (Frame (Layout.Header_IEs_First .. Layout.Header_IEs_Last)));
   --  Perform authenticated decryption of the Frame buffer using the AEAD
   --  inverse transformation described in Section 9.3.5 of IEEE 802.15.4-2024.
   --
   --  @param Frame The complete incoming MAC frame that is to be decrypted.
   --
   --  @param MHR The MAC header (MHR) content that was decoded from the Frame
   --    buffer.
   --
   --  @param Layout Specifies the ranges of the header IEs and MAC payload
   --    parts in the Frame buffer.
   --
   --  @param Key Contains the key ID to use to decrypt the Frame payload.
   --
   --  @param Device The device descriptor to use to decrypt the Frame payload.
   --
   --  @param Frame_Counter The frame counter value to use to decrypt the
   --    frame payload.
   --
   --  @param Status `Success` indicates that the frame as authenticated and
   --    decrypted successfully. Any other value indicates an error.

end AdaBee.MAC.MLME.Security_Procedures.AEAD_Transforms;
