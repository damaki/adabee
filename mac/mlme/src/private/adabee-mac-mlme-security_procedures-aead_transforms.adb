--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0
--

with AdaBee.MAC.Frames.Beacons;
with AdaBee.MAC.Frames.Payloads;
with AdaBee.MAC.Frames.Headers.Decoder_Model.Lemmas;
with AdaBee.MAC.Frames.Headers.Encoder_Model.Lemmas;
with AdaBee.MAC.Frames.Headers.Model_Equivalence;

package body AdaBee.MAC.MLME.Security_Procedures.AEAD_Transforms
  with SPARK_Mode
is

   function To_MAC_Status
     (Status : AdaBee.Crypto.Status_Code) return AdaBee.MAC.Status_Code
   is (case Status is
         when AdaBee.Crypto.Success                => Success,
         when AdaBee.Crypto.Not_Supported          => Unsupported_Security,
         when AdaBee.Crypto.Hardware_Error
            | AdaBee.Crypto.Invalid_Key
            | AdaBee.Crypto.Authentication_Failure => Security_Error);

   procedure Construct_Non_TSCH_Nonce
     (Nonce          : out Byte_Array;
      Device         : Security_Types.Device_Descriptor;
      Frame_Counter  : Security_Types.Frame_Counter_Number;
      Security_Level : Frames.Headers.Security_Level_Field)
   with
     Inline,
     Relaxed_Initialization => Nonce,
     Global                 => null,
     Pre                    => Nonce'First = 1 and then Nonce'Last = 13,
     Post                   => Nonce'Initialized;
   --  Construct the 13-octet nonce for non-TSCH mode as specified in
   --  Section 9.3.2.1 of IEEE 802.15.4-2024.

   procedure Calculate_AEAD_Data_Ranges
     (Frame            : Byte_Array;
      MHR              : Frames.Headers.Valid_MAC_Header;
      Layout           : Frames.Layouts.Frame_Layout;
      Status           : out Status_Code;
      A_Data_First     : out Positive;
      A_Data_Last      : out Natural;
      Ciphertext_First : out Positive;
      Ciphertext_Last  : out Natural;
      MIC_First        : out Positive;
      MIC_Last         : out Natural)
   with
     Inline,
     Relaxed_Initialization => Layout,
     Global                 => null,
     Pre                    =>
       Frames.Headers.Decoder_Model.Is_MHR_Valid (Frame)
       and then MHR.Aux_Security_Header.Security_Enabled = Enabled
       and then MHR.Aux_Security_Header.Security_Level not in None | Reserved
       and then
         Frame'Length
         >= Frames.Headers.Encoder_Model.MHR_Length_Excluding_IEs (MHR)
       and then
         Frames.Headers.Encoder_Model.MHR_Equal_Excluding_IEs (MHR, Frame)
       and then Layout.MAC_Payload_First'Initialized
       and then Layout.MAC_Payload_Last'Initialized
       and then Layout.MAC_Payload_Last_Before_MIC'Initialized
       and then
         Frames.Layouts.Formal_Model.MAC_Payload_Layout_Matches_Model
           (Frame, Layout),
     Post                   =>
       (if Status = Success
        then
          --  Indices are in range of the Frame buffer
          A_Data_First in Frame'Range
          and then A_Data_Last in Frame'Range
          and then A_Data_First < A_Data_Last
          and then
            (if Ciphertext_First <= Ciphertext_Last
             then
               Ciphertext_First in Frame'Range
               and then Ciphertext_Last in Frame'Range
               and then
                 Ciphertext_First
                 in Layout.MAC_Payload_First .. Layout.MAC_Payload_Last
               and then
                 Ciphertext_Last
                 in Layout.MAC_Payload_First .. Layout.MAC_Payload_Last)
          and then
            (if MIC_First <= MIC_Last
             then MIC_First in Frame'Range and then MIC_Last in Frame'Range)

          --  The MIC length is set according to the formal spec
          and then
            (MIC_Last - MIC_First) + 1
            = Frames.Headers.Decoder_Model.Get_MIC_Length (Frame)

          --  The a-data, ciphertext, and MIC ranges do not overlap
          and then
            AdaBee.Crypto.No_Overlap
              (A_Data_First, A_Data_Last, Ciphertext_First, Ciphertext_Last)
          and then
            AdaBee.Crypto.No_Overlap
              (A_Data_First, A_Data_Last, MIC_First, MIC_Last)
          and then
            AdaBee.Crypto.No_Overlap
              (Ciphertext_First, Ciphertext_Last, MIC_First, MIC_Last)

          --  The entire MHR is part of the encapsulated data
          and then A_Data_First = Frame'First
          and then
            A_Data_Last
            >= Frame'First
               + (Frames.Headers.Decoder_Model.MHR_Length (Frame) - 1));
   --  Calculates the ranges of the a-data and c-data in the Frame buffer.
   --
   --  The a-data is the data that is authenticated, but not encrypted.
   --
   --  The c-data is the concatenation of the encrypted private payload and the
   --  MIC.
   --
   --  Ref. IEEE 802.15.4-2024 Section 9.3.5.3

   --------------------------------
   -- Calculate_AEAD_Data_Ranges --
   --------------------------------

   procedure Calculate_AEAD_Data_Ranges
     (Frame            : Byte_Array;
      MHR              : Frames.Headers.Valid_MAC_Header;
      Layout           : Frames.Layouts.Frame_Layout;
      Status           : out Status_Code;
      A_Data_First     : out Positive;
      A_Data_Last      : out Natural;
      Ciphertext_First : out Positive;
      Ciphertext_Last  : out Natural;
      MIC_First        : out Positive;
      MIC_Last         : out Natural)
   is
      use all type AdaBee.MAC.Frames.Headers.Frame_Version_Field;

      MIC_Length : constant Natural :=
        Natural
          (Frames.Payloads.MIC_Length_LUT
             (MHR.Aux_Security_Header.Security_Level));

      Beacon_Payload_First : Positive;
      Beacon_Payload_Last  : Natural;
   begin

      --  Reject frames where the MAC Payload is too small to contain the
      --  requested MIC.

      if Frames.Layouts.MAC_Payload_Length (Layout) < MIC_Length then
         Status := Malformed_Frame;
         A_Data_First := 1;
         A_Data_Last := 0;
         Ciphertext_First := 1;
         Ciphertext_Last := 0;
         MIC_First := 1;
         MIC_Last := 0;
         return;
      end if;

      Frames.Headers.Model_Equivalence.Lemma_MHR_Length_Excluding_IEs_Equal
        (MHR, Frame);

      pragma Assert (Frame'Last = Layout.MAC_Payload_Last + Frames.FCS_Length);
      pragma
        Assert
          (Frames.Headers.Decoder_Model.Get_MAC_Payload_Offset (Frame)
           = Frames.Headers.Decoder_Model.MHR_Length (Frame));
      pragma
        Assert
          (Frames.Headers.Decoder_Model.Get_MAC_Payload_Length (Frame)
           >= MIC_Length);

      Status := Success;
      A_Data_First := Frame'First;
      MIC_First := Layout.MAC_Payload_Last - (MIC_Length - 1);
      MIC_Last := Layout.MAC_Payload_Last;

      --  Determine the c data and a data parts of the Frame buffer as per
      --  Section 9.3.5.3 of IEEE 802.15.4-2024

      if MHR.Aux_Security_Header.Security_Level
         in ENC_MIC_32 | ENC_MIC_64 | ENC_MIC_128
      then
         --  Handle exceptions to the Private Payload field and Open Payload
         --  field definitions.
         --
         --  Ref. Table 9-1 of IEEE 802.15.4-2024

         if MHR.Frame_Version in IEEE_802_15_4_2003 | IEEE_802_15_4_2006 then
            case MHR.Frame_Type is
               when Beacon      =>
                  --  The Private Payload field is the Beacon Payload field.
                  --
                  --  The Open Payload field is all other fields in the MAC
                  --  payload field (Superframe Spec, GTS Info, Pending
                  --  Addresses).
                  Frames.Beacons.Get_Legacy_Beacon_Payload_Range
                    (Frame_Payload        =>
                       Frame (Layout.MAC_Payload_First .. MIC_First - 1),
                     Beacon_Payload_First => Beacon_Payload_First,
                     Beacon_Payload_Last  => Beacon_Payload_Last);

                  if Beacon_Payload_First <= Beacon_Payload_Last then
                     A_Data_Last := Beacon_Payload_First - 1;
                  else
                     A_Data_Last := MIC_First - 1;
                  end if;

               when MAC_Command =>
                  --  The Private Payload field is the Content field of the
                  --  MAC command.
                  --
                  --  The Open Payload field is the Command ID field.
                  if Layout.MAC_Payload_First < MIC_First then
                     A_Data_Last := Layout.MAC_Payload_First;
                  else
                     A_Data_Last := Layout.MAC_Payload_First - 1;
                  end if;

               when others      =>
                  --  Frame version 0b00 and 0b01 do not have
                  A_Data_Last := Layout.MAC_Payload_First - 1;
            end case;

         else
            A_Data_Last := Layout.MAC_Payload_First - 1;
         end if;

         --  The Encrypted Private Payload is any data between the a-data and
         --  the MIC field.

         Ciphertext_First := A_Data_Last + 1;
         Ciphertext_Last := MIC_First - 1;
      else
         --  Authenticated-only packet
         A_Data_Last := MIC_First - 1;
         Ciphertext_First := 1;
         Ciphertext_Last := 0;
      end if;
   end Calculate_AEAD_Data_Ranges;

   ---------------------------------
   -- AEAD_Inverse_Transformation --
   ---------------------------------

   procedure AEAD_Inverse_Transformation
     (Frame         : in out Byte_Array;
      MHR           : Frames.Headers.Valid_MAC_Header;
      Layout        : Frames.Layouts.Frame_Layout;
      Key           : Security_Types.Key_Holder;
      Device        : Security_Types.Device_Descriptor;
      Frame_Counter : Security_Types.Frame_Counter_Number;
      Status        : out Status_Code)
   is
      Frame_Old : constant Byte_Array := Frame
      with Ghost;

      Index_Before_MIC : Positive
      with Ghost;

      A_Data_First : Positive;
      A_Data_Last  : Natural;

      Ciphertext_First : Positive;
      Ciphertext_Last  : Natural;

      MIC_First : Positive;
      MIC_Last  : Natural;

      Nonce : Byte_Array (1 .. 13)
      with Relaxed_Initialization;

      Crypto_Status : AdaBee.Crypto.Status_Code;
   begin
      Calculate_AEAD_Data_Ranges
        (Frame            => Frame,
         MHR              => MHR,
         Layout           => Layout,
         Status           => Status,
         A_Data_First     => A_Data_First,
         A_Data_Last      => A_Data_Last,
         Ciphertext_First => Ciphertext_First,
         Ciphertext_Last  => Ciphertext_Last,
         MIC_First        => MIC_First,
         MIC_Last         => MIC_Last);

      if Status = Success then
         Construct_Non_TSCH_Nonce
           (Nonce,
            Device,
            Frame_Counter,
            MHR.Aux_Security_Header.Security_Level);

         AdaBee.Crypto.Authenticated_Decrypt
           (Key              => Key.Key_ID,
            Nonce            => Nonce,
            Buffer           => Frame,
            Auth_Data_First  => A_Data_First,
            Auth_Data_Last   => A_Data_Last,
            Ciphertext_First => Ciphertext_First,
            Ciphertext_Last  => Ciphertext_Last,
            MIC_First        => MIC_First,
            MIC_Last         => MIC_Last,
            Status           => Crypto_Status);

         Status := To_MAC_Status (Crypto_Status);

         Frames.Headers.Model_Equivalence.Lemma_MHR_Length_Excluding_IEs_Equal
           (MHR, Frame_Old);

         Frames.Headers.Encoder_Model.Lemmas.Lemma_MHR_Preserved_Excluding_IEs
           (Frame_Old, Frame, MHR);

         Frames.Layouts.Formal_Model.Lemma_MAC_Header_Layout_Preserved
           (Frame_Old, Frame, Layout);

         Frames.Layouts.Formal_Model.Lemma_MAC_Payload_Layout_Preserved
           (Frame_Old, Frame, Layout);

         Frames.Headers.Decoder_Model.Lemmas.Lemma_MHR_Valid_Preserved
           (Frame_Old, Frame);
      end if;

      if MHR.IE_Present = Present then
         Index_Before_MIC :=
           Frame_Old'Last
           - (Frames.FCS_Length
              + Frames.Headers.Decoder_Model.Get_MIC_Length (Frame_Old));

         pragma
           Assert
             (Frames.Headers.Decoder_Model.Get_MIC_Length (Frame)
              = Frames.Headers.Decoder_Model.Get_MIC_Length (Frame_Old));

         Frames
           .Info_Elements
           .Headers
           .Lemmas
           .Lemma_IE_List_Length_Implies_Terminated
              (Frame_Old (Layout.Header_IEs_First .. Index_Before_MIC),
               Layout.Header_IEs_First);

         Frames.Info_Elements.Headers.Lemmas.Lemma_Valid_IE_List_Preserved
           (B1 => Frame_Old (Layout.Header_IEs_First .. Index_Before_MIC),
            B2 => Frame (Layout.Header_IEs_First .. Layout.Header_IEs_Last),
            X1 => Layout.Header_IEs_First,
            X2 => Layout.Header_IEs_First);

         Frames.Info_Elements.Headers.Lemmas.Lemma_Last_IE_Header_Preserved
           (B1 => Frame_Old (Layout.Header_IEs_First .. Index_Before_MIC),
            B2 => Frame (Layout.Header_IEs_First .. Index_Before_MIC),
            X1 => Layout.Header_IEs_First,
            X2 => Layout.Header_IEs_First);
      end if;
   end AEAD_Inverse_Transformation;

   ------------------------------
   -- Construct_Non_TSCH_Nonce --
   ------------------------------

   procedure Construct_Non_TSCH_Nonce
     (Nonce          : out Byte_Array;
      Device         : Security_Types.Device_Descriptor;
      Frame_Counter  : Security_Types.Frame_Counter_Number;
      Security_Level : Frames.Headers.Security_Level_Field) is
   begin
      --  Ref. IEEE 802.15.4-2024 Section 9.3.2

      Nonce (1 .. 8) := Frames.Headers.To_Bytes (Device.Ext_Address);
      Nonce (9 .. 12) :=
        Frames.Headers.To_Bytes
          (Frames.Headers.Frame_Counter_Field (Frame_Counter));
      Nonce (13) :=
        Bits_8 (Frames.Headers.Security_Level_Field'Pos (Security_Level));
   end Construct_Non_TSCH_Nonce;

end AdaBee.MAC.MLME.Security_Procedures.AEAD_Transforms;
