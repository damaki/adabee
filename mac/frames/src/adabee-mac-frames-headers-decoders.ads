--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0
--
with AdaBee.MAC.Frames.Headers.Decoder_Model;
with AdaBee.MAC.Frames.Headers.Encoder_Model;
with AdaBee.MAC.Frames.Info_Elements.Headers;
with AdaBee.MAC.Frames.Layouts;

--  @summary
--  Utilities for decoding the MAC header (MHR) part of the frame.
--
--  @description
--  The MHR can be partially decoded to quickly decode the address fields and
--  auxiliary security headers, without spending time also decoding the header
--  information elements (IEs). This is useful in some cases, such as quickly
--  determining the source address to send an acknowledgement.

package AdaBee.MAC.Frames.Headers.Decoders
  with Elaborate_Body, SPARK_Mode, Always_Terminates
is

   use type AdaBee.MAC.Frames.Info_Elements.Headers.Element_ID_Field;

   procedure Decode_MHR_Partial
     (Buffer : Byte_Array;
      MHR    : out MAC_Header;
      Length : out Natural;
      Result : out Status_Code)
   with
     Global                 => null,
     Relaxed_Initialization => MHR,
     Pre                    => Buffer'Length > 0 and then not MHR'Constrained,
     Post                   =>
       Length <= Buffer'Length
       and then Length <= Max_MHR_Length
       and then
         (Result = Success) = Decoder_Model.Is_MHR_Valid_Excluding_IEs (Buffer)
       and then
         (if Result = Success
          then
            MHR'Initialized
            and then Length = Decoder_Model.MHR_Length_Excluding_IEs (Buffer)
            and then Length <= Buffer'Length
            and then Is_Valid (MHR)
            and then Encoder_Model.MHR_Equal_Excluding_IEs (MHR, Buffer));
   --  Decode the first part of the MAC Header, up to (and including) the
   --  auxiliary security header.
   --
   --  This partially decodes the MHR; it decodes all fields of the MHR except
   --  for the header IEs.
   --
   --  @param Buffer Buffer containing the entire MAC frame to be decoded.
   --  @param MHR The decoded header fields are written here.
   --  @param Length The length of the MHR up to (and including) the auxiliary
   --    security header, but excluding the header IEs.
   --  @param Result Success if the MAC header was successfully decoded, or
   --    any other value to indicate an error.

   procedure Decode_MHR_Header_IEs
     (Buffer          : Byte_Array;
      MHR             : Valid_MAC_Header;
      MHR_Length      : Natural;
      Layout          : out Layouts.Frame_Layout;
      Has_Payload_IEs : out Boolean;
      Result          : out Status_Code)
   with
     Global                 => null,
     Relaxed_Initialization => Layout,
     Pre                    =>
       Decoder_Model.Is_MHR_Valid_Excluding_IEs (Buffer)
       and then MHR_Length = Decoder_Model.MHR_Length_Excluding_IEs (Buffer)
       and then Buffer'Length >= Encoder_Model.MHR_Length_Excluding_IEs (MHR)
       and then Encoder_Model.MHR_Equal_Excluding_IEs (MHR, Buffer)
       and then Decoder_Model.Is_Header_IEs_Present (Buffer),
     Post                   =>
       (Result = Success)
       = (Decoder_Model.Is_Header_IEs_Valid (Buffer)
          and then Decoder_Model.Is_MAC_Payload_Valid (Buffer))

       and then
         (if Result = Success
          then
            Layout.Header_IEs_First'Initialized
            and then Layout.Header_IEs_Last'Initialized
            and then Layout.MAC_Payload_First'Initialized
            and then Layout.MAC_Payload_Last'Initialized
            and then Layout.MAC_Payload_Last_Before_MIC'Initialized

            and then
              Layouts.Formal_Model.MAC_Header_Layout_Matches_Model
                (Buffer, Layout)
            and then
              Layouts.Formal_Model.MAC_Payload_Layout_Matches_Model
                (Buffer, Layout)
            and then
              Layouts.Formal_Model.Layout_Header_IEs_Valid (Buffer, Layout)
            and then
              (if not Has_Payload_IEs
               then
                 Layout'Initialized
                 and then
                   Layouts.Formal_Model.Layout_Matches_Model (Buffer, Layout))

            and then
              Info_Elements.Headers.Lists.Formal_Model.IE_List_Length
                (Buffer (Layout.Header_IEs_First .. Layout.Header_IEs_Last))
              = Decoder_Model.Get_Header_IEs_Length (Buffer)

            --  Has_Payload_IEs denotes whether a payload IE list is present
            --  according to the formal spec.
            and then
              Has_Payload_IEs = Decoder_Model.Is_Payload_IE_Present (Buffer));
   --  Decode the header IE part of the MAC header (MHR).
   --
   --  This procedure determines the length of the header IEs and performs a
   --  quick validity check to ensure that the header IEs fit in the bounds of
   --  the Buffer.
   --
   --  This function must be called only if the Frame Control field of the MHR
   --  indicates that an IE list is present.
   --
   --  This also determines the range of the MAC payload, which starts
   --  immediately after the header IEs.
   --
   --  @param Buffer Buffer containing the entire MAC frame to be decoded.
   --  @param MHR The MAC header data that was previously decoded.
   --  @param MHR_Length The length of the MHR up to (and including) the
   --    auxiliary security header (i.e. excluding the header IEs).
   --  @param Layout If the header IE list was decoded successfully, then the
   --    ranges of the header IEs and MAC payload parts of the frame buffer are
   --    stored here.
   --  @param Has_Payload_IEs This is set to true if the header IE list
   --    indicates that the MAC payload contains payload IEs. Specifically,
   --    this is set to True when the header IEs is terminated by a
   --    Header Termination 1 IE (see IEEE 802.15.4-2024 Table 7-6).
   --    This is always False if no MAC payload is present.
   --  @param Result Indicates whether the header IEs were decoded
   --    successfully. This is set to Success upon success, or any other value
   --    if the frame is malformed.

   procedure Decode_MHR_Remaining
     (Buffer          : Byte_Array;
      MHR             : Valid_MAC_Header;
      MHR_Length      : Natural;
      Layout          : out Layouts.Frame_Layout;
      Has_Payload_IEs : out Boolean;
      Result          : out Status_Code)
   with
     Global                 => null,
     Relaxed_Initialization => Layout,
     Pre                    =>
       Decoder_Model.Is_MHR_Valid_Excluding_IEs (Buffer)
       and then MHR_Length = Decoder_Model.MHR_Length_Excluding_IEs (Buffer)
       and then Buffer'Length >= Encoder_Model.MHR_Length_Excluding_IEs (MHR)
       and then Encoder_Model.MHR_Equal_Excluding_IEs (MHR, Buffer),
     Post                   =>
       (Result = Success)
       = (Decoder_Model.Is_MHR_Valid (Buffer)
          and then Decoder_Model.Is_MAC_Payload_Valid (Buffer))

       and then
         (if Result = Success
          then
            Is_Valid (MHR)
            and then Encoder_Model.MHR_Equal_Excluding_IEs (MHR, Buffer)

            and then Layout.Header_IEs_First'Initialized
            and then Layout.Header_IEs_Last'Initialized
            and then Layout.MAC_Payload_First'Initialized
            and then Layout.MAC_Payload_Last'Initialized
            and then Layout.MAC_Payload_Last_Before_MIC'Initialized

            and then
              Layouts.Formal_Model.MAC_Header_Layout_Matches_Model
                (Buffer, Layout)
            and then
              Layouts.Formal_Model.MAC_Payload_Layout_Matches_Model
                (Buffer, Layout)
            and then
              Layouts.Formal_Model.Layout_Header_IEs_Valid (Buffer, Layout)
            and then
              (if not Has_Payload_IEs
               then
                 Layout'Initialized
                 and then
                   Layouts.Formal_Model.Layout_Matches_Model (Buffer, Layout))

            --  Has_Payload_IEs is correctly set according to the formal model
            and then
              Has_Payload_IEs = Decoder_Model.Is_Payload_IE_Present (Buffer));
   --  Given a partially decoded MAC header (up to the end of the aux. security
   --  header), decode the remaininder of the MAC header and determine the
   --  range of the MAC payload.
   --
   --  @param Buffer Buffer containing the entire MAC frame to be decoded.
   --  @param MHR Contains the previously decoded MAC header data.
   --  @param Layout If the MHR was decoded successfully, then the ranges of
   --    the header IEs and MAC payload parts of the frame buffer are stored
   --    here.
   --  @param Has_Payload_IEs This is set to true if the header IE list
   --    indicates that the MAC payload contains payload IEs. Specifically,
   --    this is set to True when the header IEs is terminated by a
   --    Header Termination 1 IE (see IEEE 802.15.4-2024 Table 7-6).
   --    This is always False if no MAC payload is present.
   --  @param Result Indicates whether the header IEs were decoded
   --    successfully. This is set to Success upon success, or any other value
   --    if the frame is malformed.

   procedure Decode_MHR
     (Buffer          : Byte_Array;
      MHR             : out MAC_Header;
      Layout          : out Layouts.Frame_Layout;
      Has_Payload_IEs : out Boolean;
      Result          : out Status_Code)
   with
     Global                 => null,
     Relaxed_Initialization => (MHR, Layout),
     Pre                    => Buffer'Length > 0 and then not MHR'Constrained,
     Post                   =>
       (Result = Success)
       = (Decoder_Model.Is_MHR_Valid (Buffer)
          and then Decoder_Model.Is_MAC_Payload_Valid (Buffer))

       and then
         (if Result = Success
          then
            MHR'Initialized
            and then Is_Valid (MHR)
            and then Encoder_Model.MHR_Equal_Excluding_IEs (MHR, Buffer)

            and then Layout.Header_IEs_First'Initialized
            and then Layout.Header_IEs_Last'Initialized
            and then Layout.MAC_Payload_First'Initialized
            and then Layout.MAC_Payload_Last'Initialized
            and then Layout.MAC_Payload_Last_Before_MIC'Initialized

            and then
              Layouts.Formal_Model.MAC_Header_Layout_Matches_Model
                (Buffer, Layout)
            and then
              Layouts.Formal_Model.MAC_Payload_Layout_Matches_Model
                (Buffer, Layout)
            and then
              Layouts.Formal_Model.Layout_Header_IEs_Valid (Buffer, Layout)
            and then
              (if not Has_Payload_IEs
               then
                 Layout'Initialized
                 and then
                   Layouts.Formal_Model.Layout_Matches_Model (Buffer, Layout))

            --  Has_Payload_IEs is correctly set according to the formal model
            and then
              Has_Payload_IEs = Decoder_Model.Is_Payload_IE_Present (Buffer));
   --  Decode the MAC header (MHR) part of a frame.
   --
   --  This decodes all fields of the MHR, from the Frame Control field up to
   --  and including the header IEs (if present).
   --
   --  This also determines the range of the MAC payload part in the frame.
   --  The MAC payload is not decoded further, since it might be secured.
   --
   --  @param Buffer Buffer containing the entire MAC frame to be decoded.
   --  @param MHR The MAC header data are written here.
   --  @param Layout If the MHR was decoded successfully, then the ranges of
   --    the header IEs and MAC payload parts of the frame buffer are stored
   --    here.
   --  @param Has_Payload_IEs This is set to true if the header IE list
   --    indicates that the MAC payload contains payload IEs. Specifically,
   --    this is set to True when the header IEs is terminated by a
   --    Header Termination 1 IE (see IEEE 802.15.4-2024 Table 7-6).
   --    This is always False if no MAC payload is present.
   --  @param Result Indicates whether the header IEs were decoded
   --    successfully. This is set to Success upon success, or any other value
   --    if the frame is malformed.

end AdaBee.MAC.Frames.Headers.Decoders;
