--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0
--

--  Types and functions for keeping track of the size & positions of the the
--  main fields in a MAC frame.

with AdaBee.MAC.Frames.Headers.Decoder_Model;
with AdaBee.MAC.Frames.Info_Elements.Headers;
with AdaBee.MAC.Frames.Info_Elements.Payloads;

package AdaBee.MAC.Frames.Layouts
  with SPARK_Mode, Always_Terminates
is

   ------------------
   -- Frame_Layout --
   ------------------

   type Frame_Layout is record
      Header_IEs_First : Positive;
      --  Index of the first byte of the header IEs in the frame buffer.

      Header_IEs_Last : Natural;
      --  Index of the last byte of the header IEs in the frame buffer.
      --  This is < Header_IEs_First when header IEs are not present.

      MAC_Payload_First : Positive;
      --  Index of the first byte of the MAC payload field in the frame buffer.
      --  This is also the first byte of the payload IEs, if they are present.

      MAC_Payload_Last : Natural;
      --  Index of the last byte of the MAC payload field in the frame buffer.
      --  This is < MAC_Payload_First when the MAC payload is not present.

      MAC_Payload_Last_Before_MIC : Natural;
      --  Index of the last byte in the MAC payload field before the MIC field.
      --  This is equal to MAC_Payload_Last if the MIC is not present.

      Payload_IEs_Last : Natural;
      --  Index of the last byte of the payload IEs in the frame buffer.
      --  This is < MAC_Payload_First when the payload IEs are not present.

      Frame_Payload_First : Positive;
      --  Index of the first byte of the Frame Payload in the frame buffer.

      Frame_Payload_Last : Natural;
      --  Index of the last byte of the Frame Payload in the frame buffer.
      --  This is < Frame_Payload_First when the Frame Payload is empty.
   end record;
   --  Stores the first/last indices that mark the positions of the following
   --  fields in the frame (See Figure 7-1 of IEEE 802.15.4-2024):
   --   * header IEs
   --   * payload IEs
   --   * frame payload
   --
   --  +-----+----+------------+--------+---------+---------+-----+-----+
   --  | FCF | SN | Addressing | Header | Payload |  Frame  | MIC | FCS |
   --  |     |    |   Fields   |   IEs  |   IEs   | Payload | MIC | FCS |
   --  +-----+----+------------+--------+---------+---------+-----+-----+
   --  |       MAC Header (MHR)         |       MAC Payload       |     |
   --  +--------------------------------+-------------------------+-----+

   ----------------
   -- Attributes --
   ----------------

   function Has_Header_IEs (Layout : Frame_Layout) return Boolean
   is (Layout.Header_IEs_Last >= Layout.Header_IEs_First)
   with
     Relaxed_Initialization => Layout,
     Pre                    =>
       Layout.Header_IEs_First'Initialized
       and then Layout.Header_IEs_Last'Initialized;
   --  Returns True if the header IE list is not empty in the frame layout

   function Has_MAC_Payload (Layout : Frame_Layout) return Boolean
   is (Layout.MAC_Payload_Last >= Layout.MAC_Payload_First)
   with
     Relaxed_Initialization => Layout,
     Pre                    =>
       Layout.MAC_Payload_First'Initialized
       and then Layout.MAC_Payload_Last'Initialized;
   --  Returns True if the MAC payload is not empty in the frame layout

   function Has_Payload_IEs (Layout : Frame_Layout) return Boolean
   is (Layout.Payload_IEs_Last >= Layout.MAC_Payload_First)
   with
     Relaxed_Initialization => Layout,
     Pre                    =>
       Layout.MAC_Payload_First'Initialized
       and then Layout.Payload_IEs_Last'Initialized;
   --  Returns True if the MAC payload is not empty;
   --  Returns True if the payload IE list is not empty in the frame layout

   function Has_Frame_Payload (Layout : Frame_Layout) return Boolean
   is (Layout.Frame_Payload_First <= Layout.Frame_Payload_Last)
   with
     Relaxed_Initialization => Layout,
     Pre                    =>
       Layout.Frame_Payload_First'Initialized
       and then Layout.Frame_Payload_Last'Initialized;
   --  Returns True if the MAC payload is not empty;
   --  Returns True if the frame payload is not empty in the frame layout

   function Header_IEs_Length (Layout : Frame_Layout) return Natural
   is (if Has_Header_IEs (Layout)
       then (Layout.Header_IEs_Last - Layout.Header_IEs_First) + 1
       else 0)
   with
     Relaxed_Initialization => Layout,
     Pre                    =>
       Layout.Header_IEs_First'Initialized
       and then Layout.Header_IEs_Last'Initialized;
   --  Returns True if the MAC payload is not empty;
   --  Returns the length (in bytes) of the header IEs part of the frame

   function MAC_Payload_Length (Layout : Frame_Layout) return Natural
   is (if Has_MAC_Payload (Layout)
       then (Layout.MAC_Payload_Last - Layout.MAC_Payload_First) + 1
       else 0)
   with
     Relaxed_Initialization => Layout,
     Pre                    =>
       Layout.MAC_Payload_First'Initialized
       and then Layout.MAC_Payload_Last'Initialized;
   --  Returns True if the MAC payload is not empty;
   --  Returns the length (in bytes) of the MAC payload part of the frame

   function Payload_IEs_Length (Layout : Frame_Layout) return Natural
   is (if Has_Payload_IEs (Layout)
       then (Layout.Payload_IEs_Last - Layout.MAC_Payload_First) + 1
       else 0)
   with
     Relaxed_Initialization => Layout,
     Pre                    =>
       Layout.MAC_Payload_First'Initialized
       and then Layout.Payload_IEs_Last'Initialized;
   --  Returns True if the MAC payload is not empty;
   --  Returns the length (in bytes) of the payload IEs part of the frame

   function Frame_Payload_Length (Layout : Frame_Layout) return Natural
   is (if Has_Frame_Payload (Layout)
       then (Layout.Frame_Payload_Last - Layout.Frame_Payload_First) + 1
       else 0)
   with
     Relaxed_Initialization => Layout,
     Pre                    =>
       Layout.Frame_Payload_First'Initialized
       and then Layout.Frame_Payload_Last'Initialized;
   --  Returns True if the MAC payload is not empty;
   --  Returns the length (in bytes) of the frame payload part of the frame

   function Header_IEs_In_Range
     (Layout : Frame_Layout; Buffer : Byte_Array) return Boolean
   is (if Has_Header_IEs (Layout)
       then
         Layout.Header_IEs_First >= Buffer'First
         and then Layout.Header_IEs_Last <= Buffer'Last)
   with
     Relaxed_Initialization => Layout,
     Pre                    =>
       Layout.Header_IEs_First'Initialized
       and then Layout.Header_IEs_Last'Initialized;
   --  Returns True if the MAC payload is not empty;
   --  Returns True if the header IEs range in the Layout is within range of
   --  Buffer.

   function MAC_Payload_In_Range
     (Layout : Frame_Layout; Buffer : Byte_Array) return Boolean
   is (if Has_MAC_Payload (Layout)
       then
         Layout.MAC_Payload_First >= Buffer'First
         and then Layout.MAC_Payload_Last <= Buffer'Last)
   with
     Relaxed_Initialization => Layout,
     Pre                    =>
       Layout.MAC_Payload_First'Initialized
       and then Layout.MAC_Payload_Last'Initialized;
   --  Returns True if the MAC payload is not empty;
   --  Returns True if the MAC payload range in the Layout is within range of
   --  Buffer.

   ------------------
   -- Formal Model --
   ------------------

   --  The formal model defines the mapping between a Frame_Layout and the
   --  Decoder_Model.

   package Formal_Model
     with Ghost
   is

      function MAC_Header_Layout_Matches_Model
        (Frame : Byte_Array; Layout : Layouts.Frame_Layout) return Boolean
      is (
          --  Header IEs presence
          Has_Header_IEs (Layout)
          = Headers.Decoder_Model.Is_Header_IEs_Present (Frame)

          and then
            (if Has_Header_IEs (Layout)
             then
               --  Header_IEs_First denotes the first byte of the header IE
               --  list.
               Layout.Header_IEs_First
               = Frame'First
                 + Headers.Decoder_Model.Get_Header_IEs_Offset (Frame)

               --  Header_IEs_First denotes the last byte of the header IE
               --  list.
               and then
                 Layout.Header_IEs_Last
                 = Layout.Header_IEs_First
                   + (Headers.Decoder_Model.Get_Header_IEs_Length (Frame)
                      - 1)))
      with
        Relaxed_Initialization => Layout,
        Pre                    =>
          Headers.Decoder_Model.Is_MHR_Valid (Frame)
          and then Layout.Header_IEs_First'Initialized
          and then Layout.Header_IEs_Last'Initialized;
      --  Returns True if the Header_IEs_First and Header_IEs_Last indices
      --  correctly denote the header IE part of the MAC header, according to
      --  the decoder model's view of the frame.

      function MAC_Payload_Layout_Matches_Model
        (Frame : Byte_Array; Layout : Layouts.Frame_Layout) return Boolean
      is (
          --  MAC payload presence
          Has_MAC_Payload (Layout)
          = Headers.Decoder_Model.Is_MAC_Payload_Present (Frame)

          and then
            (if Has_MAC_Payload (Layout)
             then
               --  MAC_Payload_First denotes the first byte of the MAC payload
               --  field.
               Layout.MAC_Payload_First
               = Frame'First
                 + Headers.Decoder_Model.Get_MAC_Payload_Offset (Frame)

               --  MAC_Payload_Last denotes the last byte of the MAC payload
               --  field.
               and then
                 (Layout.MAC_Payload_Last - Layout.MAC_Payload_First) + 1
                 = Headers.Decoder_Model.Get_MAC_Payload_Length (Frame)

               and then
                 Layout.MAC_Payload_Last_Before_MIC
                 = Frame'First
                   + (Headers.Decoder_Model.Get_MIC_Offset (Frame) - 1)
             else
               Layout.MAC_Payload_Last_Before_MIC <= Layout.MAC_Payload_Last))
      with
        Relaxed_Initialization => Layout,
        Pre                    =>
          Headers.Decoder_Model.Is_MHR_Valid (Frame)
          and then Headers.Decoder_Model.Is_MAC_Payload_Valid (Frame)
          and then Layout.MAC_Payload_First'Initialized
          and then Layout.MAC_Payload_Last'Initialized
          and then Layout.MAC_Payload_Last_Before_MIC'Initialized;
      --  Returns True if the MAC_Payload_First and MAC_Payload_Last indices
      --  correctly denote the MAC Payload field in the frame, according to
      --  the decoder model's view of the frame.

      function Payload_IEs_Layout_Matches_Model
        (Frame : Byte_Array; Layout : Layouts.Frame_Layout) return Boolean
      is (MAC_Payload_Layout_Matches_Model (Frame, Layout)

          --  Payload IEs presence
          and then
            (Has_Payload_IEs (Layout)
             = Headers.Decoder_Model.Is_Payload_IE_Present (Frame))

          and then
            --  Payload_IEs_Last does not exceed the MAC payload field
            Layout.Payload_IEs_Last <= Layout.MAC_Payload_Last

          and then
            (if Has_Payload_IEs (Layout)
             then
               --  Payload_IEs_Last denotes the last byte of the payload IE
               --  list.
               Layout.Payload_IEs_Last
               = Layout.MAC_Payload_First
                 + (Info_Elements.Payloads.Lists.Formal_Model.IE_List_Length
                      (Headers
                         .Decoder_Model
                         .Get_MAC_Payload_Content_Excluding_MIC (Frame))
                    - 1)))
      with
        Relaxed_Initialization => Layout,
        Pre                    =>
          Headers.Decoder_Model.Is_MHR_Valid (Frame)
          and then Headers.Decoder_Model.Is_Payload_IE_Valid (Frame)
          and then Layout.MAC_Payload_First'Initialized
          and then Layout.MAC_Payload_Last'Initialized
          and then Layout.MAC_Payload_Last_Before_MIC'Initialized
          and then Layout.Payload_IEs_Last'Initialized;
      --  Returns True if the Payload_IEs_Last index correctly denote the
      --  end of the payload IEs sub-field of the MAC Payload field, according
      --  to the decoder model's view of the frame.

      function Frame_Payload_Layout_Matches_Model
        (Frame : Byte_Array; Layout : Layouts.Frame_Layout) return Boolean
      is (
          --  Frame Payload presence
          Has_Frame_Payload (Layout)
          = Headers.Decoder_Model.Is_Frame_Payload_Present (Frame)

          and then
            (if Has_Frame_Payload (Layout)
             then
               --  Frame_Payload_First denotes the first byte of the
               --  Frame Payload field.
               Layout.Frame_Payload_First
               = Frame'First
                 + Headers.Decoder_Model.Get_Frame_Payload_Offset (Frame)

               --  Frame_Payload_Last denotes the last byte of the
               --  Frame Payload field.
               and then
                 (Layout.Frame_Payload_Last - Layout.Frame_Payload_First) + 1
                 = Headers.Decoder_Model.Get_Frame_Payload_Length (Frame)))
      with
        Relaxed_Initialization => Layout,
        Pre                    =>
          Headers.Decoder_Model.Is_MHR_Valid (Frame)
          and then Headers.Decoder_Model.Is_Payload_IE_Valid (Frame)
          and then Headers.Decoder_Model.Is_MAC_Payload_Valid (Frame)
          and then Layout.Frame_Payload_First'Initialized
          and then Layout.Frame_Payload_Last'Initialized;
      --  Returns True if the Frame_Payload_First and Frame_Payload_Last
      --  indices correctly denotes the Frame Payload part of the frame
      --  according to the decode model's view of the frame.

      function Layout_Matches_Model
        (Frame : Byte_Array; Layout : Layouts.Frame_Layout) return Boolean
      is (MAC_Header_Layout_Matches_Model (Frame, Layout)
          and then MAC_Payload_Layout_Matches_Model (Frame, Layout)
          and then Payload_IEs_Layout_Matches_Model (Frame, Layout)
          and then Frame_Payload_Layout_Matches_Model (Frame, Layout))
      with
        Pre =>
          Headers.Decoder_Model.Is_MHR_Valid (Frame)
          and then Headers.Decoder_Model.Is_Payload_IE_Valid (Frame)
          and then Headers.Decoder_Model.Is_MAC_Payload_Valid (Frame);
      --  Returns True if all fields in Layout correctly denote the positions
      --  of their respective parts of the frame according to the decoder
      --  model's view of the frame.

      function Layout_Header_IEs_Valid
        (Frame : Byte_Array; Layout : Frame_Layout) return Boolean
      is (if Has_Header_IEs (Layout)
          then
            Info_Elements.Headers.Lists.Formal_Model.Valid_IE_List
              (Frame (Layout.Header_IEs_First .. Layout.Header_IEs_Last)))
      with
        Relaxed_Initialization => Layout,
        Pre                    =>
          Headers.Decoder_Model.Is_MHR_Valid (Frame)
          and then Layout.Header_IEs_First'Initialized
          and then Layout.Header_IEs_Last'Initialized
          and then MAC_Header_Layout_Matches_Model (Frame, Layout);

      function Layout_Payload_IEs_Valid
        (Frame : Byte_Array; Layout : Frame_Layout) return Boolean
      is (if Has_Payload_IEs (Layout)
          then
            Info_Elements.Payloads.Lists.Formal_Model.Valid_IE_List
              (Frame (Layout.MAC_Payload_First .. Layout.Payload_IEs_Last)))
      with
        Relaxed_Initialization => Layout,
        Pre                    =>
          Headers.Decoder_Model.Is_MHR_Valid (Frame)
          and then Headers.Decoder_Model.Is_Payload_IE_Valid (Frame)
          and then Layout.MAC_Payload_First'Initialized
          and then Layout.MAC_Payload_Last'Initialized
          and then Layout.MAC_Payload_Last_Before_MIC'Initialized
          and then Layout.Payload_IEs_Last'Initialized
          and then Payload_IEs_Layout_Matches_Model (Frame, Layout);

      procedure Lemma_MAC_Header_Layout_Preserved
        (F1, F2 : Byte_Array; Layout : Frame_Layout)
      with
        Relaxed_Initialization => Layout,
        Pre                    =>
          Headers.Decoder_Model.Is_MHR_Valid (F1)
          and then Layout.Header_IEs_First'Initialized
          and then Layout.Header_IEs_Last'Initialized
          and then MAC_Header_Layout_Matches_Model (F1, Layout)
          and then F2'First = F1'First
          and then F2'Last = F1'Last
          and then
            F1
              (F1'First
               .. F1'First + (Headers.Decoder_Model.MHR_Length (F1) - 1))
            = F2
                (F2'First
                 .. F2'First + (Headers.Decoder_Model.MHR_Length (F1) - 1)),
        Post                   => MAC_Header_Layout_Matches_Model (F2, Layout);
      --  Lemma to prove that the layout is equal between two frame buffers
      --  when the memory containing the MAC header is equal.

      procedure Lemma_MAC_Payload_Layout_Preserved
        (F1, F2 : Byte_Array; Layout : Frame_Layout)
      with
        Relaxed_Initialization => Layout,
        Pre                    =>
          Headers.Decoder_Model.Is_MHR_Valid (F1)
          and then Layout.MAC_Payload_First'Initialized
          and then Layout.MAC_Payload_Last'Initialized
          and then Layout.MAC_Payload_Last_Before_MIC'Initialized
          and then MAC_Payload_Layout_Matches_Model (F1, Layout)
          and then F2'First = F1'First
          and then F2'Last = F1'Last
          and then
            F1
              (F1'First
               .. F1'First + (Headers.Decoder_Model.MHR_Length (F1) - 1))
            = F2
                (F2'First
                 .. F2'First + (Headers.Decoder_Model.MHR_Length (F1) - 1)),
        Post                   =>
          MAC_Payload_Layout_Matches_Model (F2, Layout);
      --  Lemma to prove that the MAC payload layout is equal between two frame
      --  buffers when the memory containing the MAC header is equal.

   end Formal_Model;

end AdaBee.MAC.Frames.Layouts;
