--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

package AdaBee.MAC.Frames.Headers.Encoder_Model.Lemmas
  with Ghost, SPARK_Mode, Always_Terminates
is

   -------------------------
   -- Preservation Lemmas --
   -------------------------

   --  These lemmas prove that the equivalence of a MAC_Header record and the
   --  encoded frame is preserved across two frame buffers when the memory
   --  containing the encoded frame is equal.

   procedure Lemma_Frame_Control_Preserved
     (F1, F2 : Byte_Array; MHR : Valid_MAC_Header)
   with
     Global => null,
     Pre    =>
       F1'Length >= MHR_Length_Excluding_IEs (MHR)
       and then Frame_Control_Equal (MHR, F1)
       and then F2'Length >= MHR_Length_Excluding_IEs (MHR)
       and then
         F1 (F1'First .. F1'First + (MHR_Length_Excluding_IEs (MHR) - 1))
         = F2 (F2'First .. F2'First + (MHR_Length_Excluding_IEs (MHR) - 1)),
     Post   => Frame_Control_Equal (MHR, F2);

   procedure Lemma_Security_Control_Preserved
     (F1, F2 : Byte_Array; MHR : Valid_MAC_Header)
   with
     Global => null,
     Pre    =>
       F1'Length >= MHR_Length_Excluding_IEs (MHR)
       and then Frame_Control_Equal (MHR, F1)
       and then Security_Control_Equal (MHR, F1)
       and then F2'Length >= MHR_Length_Excluding_IEs (MHR)
       and then
         F1 (F1'First .. F1'First + (MHR_Length_Excluding_IEs (MHR) - 1))
         = F2 (F2'First .. F2'First + (MHR_Length_Excluding_IEs (MHR) - 1)),
     Post   => Security_Control_Equal (MHR, F2);

   procedure Lemma_Addressing_Fields_Preserved
     (F1, F2 : Byte_Array; MHR : Valid_MAC_Header)
   with
     Global => null,
     Pre    =>
       F1'Length >= MHR_Length_Excluding_IEs (MHR)
       and then Frame_Control_Equal (MHR, F1)
       and then Sequence_Number_Equal (MHR, F1)
       and then Destination_Address_Equal (MHR, F1)
       and then Source_Address_Equal (MHR, F1)
       and then Destination_PAN_ID_Equal (MHR, F1)
       and then Source_PAN_ID_Equal (MHR, F1)
       and then F2'Length >= MHR_Length_Excluding_IEs (MHR)
       and then
         F1 (F1'First .. F1'First + (MHR_Length_Excluding_IEs (MHR) - 1))
         = F2 (F2'First .. F2'First + (MHR_Length_Excluding_IEs (MHR) - 1)),
     Post   =>
       Sequence_Number_Equal (MHR, F2)
       and then Destination_Address_Equal (MHR, F2)
       and then Source_Address_Equal (MHR, F2)
       and then Destination_PAN_ID_Equal (MHR, F2)
       and then Source_PAN_ID_Equal (MHR, F2);

   procedure Lemma_Aux_Security_Header_Preserved
     (F1, F2 : Byte_Array; MHR : Valid_MAC_Header)
   with
     Global => null,
     Pre    =>
       F1'Length >= MHR_Length_Excluding_IEs (MHR)
       and then Frame_Control_Equal (MHR, F1)
       and then Aux_Security_Header_Equal (MHR, F1)
       and then F2'Length >= MHR_Length_Excluding_IEs (MHR)
       and then
         F1 (F1'First .. F1'First + (MHR_Length_Excluding_IEs (MHR) - 1))
         = F2 (F2'First .. F2'First + (MHR_Length_Excluding_IEs (MHR) - 1)),
     Post   => Aux_Security_Header_Equal (MHR, F2);

   procedure Lemma_MHR_Preserved_Excluding_IEs
     (F1, F2 : Byte_Array; MHR : Valid_MAC_Header)
   with
     Global => null,
     Pre    =>
       F1'Length >= MHR_Length_Excluding_IEs (MHR)
       and then MHR_Equal_Excluding_IEs (MHR, F1)
       and then F2'Length >= MHR_Length_Excluding_IEs (MHR)
       and then
         F1 (F1'First .. F1'First + (MHR_Length_Excluding_IEs (MHR) - 1))
         = F2 (F2'First .. F2'First + (MHR_Length_Excluding_IEs (MHR) - 1)),
     Post   => MHR_Equal_Excluding_IEs (MHR, F2);

end AdaBee.MAC.Frames.Headers.Encoder_Model.Lemmas;
