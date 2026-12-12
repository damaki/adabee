--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--
with AdaBee.MAC.Frames.Headers.Decoder_Model;
with AdaBee.MAC.Frames.Headers.Encoder_Model;
with AdaBee.MAC.Frames.Info_Elements.Headers;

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
     (Buffer            : Byte_Array;
      MHR               : Valid_MAC_Header;
      MHR_Length        : Natural;
      Header_IE_Last    : out Natural;
      MAC_Payload_First : out Positive;
      MAC_Payload_Last  : out Natural;
      Has_Payload_IEs   : out Boolean;
      Result            : out Status_Code)
   with
     Global => null,
     Pre    =>
       Decoder_Model.Is_MHR_Valid_Excluding_IEs (Buffer)
       and then MHR_Length = Decoder_Model.MHR_Length_Excluding_IEs (Buffer)
       and then Buffer'Length >= Encoder_Model.MHR_Length_Excluding_IEs (MHR)
       and then Encoder_Model.MHR_Equal_Excluding_IEs (MHR, Buffer)
       and then Decoder_Model.Is_Header_IEs_Present (Buffer),
     Post   =>
       (Result = Success) = Decoder_Model.Is_Header_IEs_Valid (Buffer)

       and then
         (if Result = Success
          then
            Header_IE_Last in Buffer'Range
            --  MAC payload first/last indices denote the range of Buffer that
            --  contains the MAC payload.
            and then
              MAC_Payload_First
              = Buffer'First + Decoder_Model.Get_MAC_Payload_Offset (Buffer)
            and then MAC_Payload_Last = Buffer'Last - FCS_Length

            --  Header_IE_Last is set to the index of the last byte of the
            --  header IE list.
            and then
              Header_IE_Last
              = Buffer'First
                + Decoder_Model.Get_Header_IEs_Offset (Buffer)
                + (Decoder_Model.Get_Header_IEs_Length (Buffer) - 1)

            --  Valid_IE_List also holds for the slice of Buffer that exactly
            --  fits the header IE list.
            and then
              Info_Elements.Headers.Lists.Formal_Model.Valid_IE_List
                (Buffer
                   (Buffer'First
                    + Decoder_Model.Get_Header_IEs_Offset (Buffer)
                    .. Header_IE_Last))
            and then
              Info_Elements.Headers.Lists.Formal_Model.IE_List_Length
                (Buffer
                   (Buffer'First
                    + Decoder_Model.Get_Header_IEs_Offset (Buffer)
                    .. Header_IE_Last))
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
   --  @param Header_IE_Last The index in Buffer of the last byte of the header
   --    IE list.
   --  @param MAC_Payload_First The index in Buffer of the first byte of the
   --    MAC payload.
   --  @param MAC_Payload_Last The index in Buffer of the last byte of the MAC
   --    payload.
   --  @param Has_Payload_IEs This is set to true if the header IE list
   --    indicates that the MAC payload contains payload IEs. Specifically,
   --    this is set to True when the header IEs is terminated by a
   --    Header Termination 1 IE (see IEEE 802.15.4-2024 Table 7-6).
   --    This is always False if no MAC payload is present.
   --  @param Result Indicates whether the header IEs were decoded
   --    successfully. This is set to Success upon success, or any other value
   --    if the frame is malformed.

   procedure Decode_MHR_Remaining
     (Buffer            : Byte_Array;
      MHR               : Valid_MAC_Header;
      MHR_Length        : Natural;
      Header_IE_First   : out Positive;
      Header_IE_Last    : out Natural;
      MAC_Payload_First : out Positive;
      MAC_Payload_Last  : out Natural;
      Has_Payload_IEs   : out Boolean;
      Result            : out Status_Code)
   with
     Global => null,
     Pre    =>
       Decoder_Model.Is_MHR_Valid_Excluding_IEs (Buffer)
       and then MHR_Length = Decoder_Model.MHR_Length_Excluding_IEs (Buffer)
       and then Buffer'Length >= Encoder_Model.MHR_Length_Excluding_IEs (MHR)
       and then Encoder_Model.MHR_Equal_Excluding_IEs (MHR, Buffer),
     Post                   =>
       (Result = Success) = Decoder_Model.Is_MHR_Valid (Buffer)

       and then
         (if Result = Success
          then
            Is_Valid (MHR)
            and then Encoder_Model.MHR_Equal_Excluding_IEs (MHR, Buffer)

            --  If header IEs are present, then the range
            --  Header_IE_First .. Header_IE_Last in Buffer contains the
            --  IE list.
            and then
              (Header_IE_First <= Header_IE_Last) = (MHR.IE_Present = Present)
            and then
              (if MHR.IE_Present = Present
               then
                 Header_IE_First
                 = Buffer'First + Decoder_Model.Get_Header_IEs_Offset (Buffer)
                 and then
                   (Header_IE_Last - Header_IE_First) + 1
                   = Decoder_Model.Get_Header_IEs_Length (Buffer)
                 and then
                   Info_Elements.Headers.Lists.Formal_Model.Valid_IE_List
                     (Buffer (Header_IE_First .. Header_IE_Last))
                 and then
                   (Header_IE_Last - Header_IE_First) + 1
                   = Info_Elements.Headers.Lists.Formal_Model.IE_List_Length
                       (Buffer (Header_IE_First .. Header_IE_Last)))

            --  If a MAC payload is present, then the range
            --  MAC_Payload_First .. MAC_Payload_Last in Buffer contains the
            --  MAC payload
            and then
              (MAC_Payload_First <= MAC_Payload_Last)
              = Decoder_Model.Is_MAC_Payload_Present (Buffer)
            and then
              (if Decoder_Model.Is_MAC_Payload_Present (Buffer)
               then
                 MAC_Payload_First
                 = Buffer'First + Decoder_Model.Get_MAC_Payload_Offset (Buffer)
                 and then
                   MAC_Payload_Last
                   = Buffer'First
                     + Decoder_Model.Get_MAC_Payload_Offset (Buffer)
                     + (Decoder_Model.Get_MAC_Payload_Length (Buffer) - 1))

            --  Has_Payload_IEs is correctly set according to the formal model
            and then
              Has_Payload_IEs = Decoder_Model.Is_Payload_IE_Present (Buffer));
   --  Given a partially decoded MAC header (up to the end of the aux. security
   --  header), decode the remaininder of the MAC header and determine the
   --  range of the MAC payload.
   --
   --  @param Buffer Buffer containing the entire MAC frame to be decoded.
   --  @param MHR Contains the previously decoded MAC header data.
   --  @param Header_IE_First The index in Buffer of the first byte of the
   --    header IE list. This is valid only if MHR.IE_Present = Present
   --  @param Header_IE_Last The index in Buffer of the last byte of the header
   --    IE list. This is valid only if MHR.IE_Present = Present
   --  @param MAC_Payload_First The index in Buffer of the first byte of the
   --    MAC payload.
   --  @param MAC_Payload_Last The index in Buffer of the last byte of the MAC
   --    payload. If the frame does not contain a payload, then this is set to
   --    a value less than MAC_Payload_First.
   --  @param Has_Payload_IEs This is set to true if the header IE list
   --    indicates that the MAC payload contains payload IEs. Specifically,
   --    this is set to True when the header IEs is terminated by a
   --    Header Termination 1 IE (see IEEE 802.15.4-2024 Table 7-6).
   --    This is always False if no MAC payload is present.
   --  @param Result Indicates whether the header IEs were decoded
   --    successfully. This is set to Success upon success, or any other value
   --    if the frame is malformed.

   procedure Decode_MHR
     (Buffer            : Byte_Array;
      MHR               : out MAC_Header;
      Header_IE_First   : out Positive;
      Header_IE_Last    : out Natural;
      MAC_Payload_First : out Positive;
      MAC_Payload_Last  : out Natural;
      Has_Payload_IEs   : out Boolean;
      Result            : out Status_Code)
   with
     Global                 => null,
     Relaxed_Initialization => MHR,
     Pre                    => Buffer'Length > 0 and then not MHR'Constrained,
     Post                   =>
       (Result = Success) = Decoder_Model.Is_MHR_Valid (Buffer)

       and then
         (if Result = Success
          then
            MHR'Initialized
            and then Is_Valid (MHR)
            and then Encoder_Model.MHR_Equal_Excluding_IEs (MHR, Buffer)

            --  If header IEs are present, then the range
            --  Header_IE_First .. Header_IE_Last in Buffer contains the
            --  IE list.
            and then
              (Header_IE_First <= Header_IE_Last) = (MHR.IE_Present = Present)
            and then
              (if MHR.IE_Present = Present
               then
                 Header_IE_First
                 = Buffer'First + Decoder_Model.Get_Header_IEs_Offset (Buffer)
                 and then
                   (Header_IE_Last - Header_IE_First) + 1
                   = Decoder_Model.Get_Header_IEs_Length (Buffer)
                 and then
                   Info_Elements.Headers.Lists.Formal_Model.Valid_IE_List
                     (Buffer (Header_IE_First .. Header_IE_Last))
                 and then
                   (Header_IE_Last - Header_IE_First) + 1
                   = Info_Elements.Headers.Lists.Formal_Model.IE_List_Length
                       (Buffer (Header_IE_First .. Header_IE_Last)))

            --  If a MAC payload is present, then the range
            --  MAC_Payload_First .. MAC_Payload_Last in Buffer contains the
            --  MAC payload
            and then
              (MAC_Payload_First <= MAC_Payload_Last)
              = Decoder_Model.Is_MAC_Payload_Present (Buffer)
            and then
              (if Decoder_Model.Is_MAC_Payload_Present (Buffer)
               then
                 MAC_Payload_First
                 = Buffer'First + Decoder_Model.Get_MAC_Payload_Offset (Buffer)
                 and then
                   MAC_Payload_Last
                   = Buffer'First
                     + Decoder_Model.Get_MAC_Payload_Offset (Buffer)
                     + (Decoder_Model.Get_MAC_Payload_Length (Buffer) - 1))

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
   --  @param Header_IE_First The index in Buffer of the first byte of the
   --    header IE list. This is valid only if MHR.IE_Present = Present
   --  @param Header_IE_Last The index in Buffer of the last byte of the header
   --    IE list. This is valid only if MHR.IE_Present = Present
   --  @param MAC_Payload_First The index in Buffer of the first byte of the
   --    MAC payload.
   --  @param MAC_Payload_Last The index in Buffer of the last byte of the MAC
   --    payload. If the frame does not contain a payload, then this is set to
   --    a value less than MAC_Payload_First.
   --  @param Has_Payload_IEs This is set to true if the header IE list
   --    indicates that the MAC payload contains payload IEs. Specifically,
   --    this is set to True when the header IEs is terminated by a
   --    Header Termination 1 IE (see IEEE 802.15.4-2024 Table 7-6).
   --    This is always False if no MAC payload is present.
   --  @param Result Indicates whether the header IEs were decoded
   --    successfully. This is set to Success upon success, or any other value
   --    if the frame is malformed.

end AdaBee.MAC.Frames.Headers.Decoders;
