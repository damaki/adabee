--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

with AdaBee.MAC.Frames.Headers.Decoder_Model.Lemmas;
with AdaBee.MAC.Frames.Headers.Model_Equivalence;

package body AdaBee.MAC.Frames.Headers.Encoder_Model.Lemmas
  with SPARK_Mode
is

   ---------------------------------------
   -- Lemma_Addressing_Fields_Preserved --
   ---------------------------------------

   procedure Lemma_Addressing_Fields_Preserved
     (F1, F2 : Byte_Array; MHR : Valid_MAC_Header) is
   begin
      Decoder_Model.Lemmas.Lemma_Addressing_Fields_Preserved (F1, F2);
      Lemma_Frame_Control_Preserved (F1, F2, MHR);
   end Lemma_Addressing_Fields_Preserved;

   -----------------------------------
   -- Lemma_Frame_Control_Preserved --
   -----------------------------------

   procedure Lemma_Frame_Control_Preserved
     (F1, F2 : Byte_Array; MHR : Valid_MAC_Header)
   is
      pragma Unreferenced (MHR);
   begin
      Decoder_Model.Lemmas.Lemma_Frame_Control_Preserved (F1, F2);
   end Lemma_Frame_Control_Preserved;

   --------------------------------------
   -- Lemma_Security_Control_Preserved --
   --------------------------------------

   procedure Lemma_Security_Control_Preserved
     (F1, F2 : Byte_Array; MHR : Valid_MAC_Header)
   is
      pragma Unreferenced (MHR);
   begin
      Decoder_Model.Lemmas.Lemma_Frame_Control_Preserved (F1, F2);
      Decoder_Model.Lemmas.Lemma_Security_Control_Preserved (F1, F2);
   end Lemma_Security_Control_Preserved;

   -----------------------------------------
   -- Lemma_Aux_Security_Header_Preserved --
   -----------------------------------------

   procedure Lemma_Aux_Security_Header_Preserved
     (F1, F2 : Byte_Array; MHR : Valid_MAC_Header) is
   begin
      Lemma_Frame_Control_Preserved (F1, F2, MHR);
      Lemma_Security_Control_Preserved (F1, F2, MHR);
      Decoder_Model.Lemmas.Lemma_Key_ID_Preserved (F1, F2);
      Decoder_Model.Lemmas.Lemma_Aux_Security_Header_Preserved (F1, F2);

      Model_Equivalence.Lemma_Get_Aux_Security_Header_Equivalence (MHR, F1);
   end Lemma_Aux_Security_Header_Preserved;

   ---------------------------------------
   -- Lemma_MHR_Preserved_Excluding_IEs --
   ---------------------------------------

   procedure Lemma_MHR_Preserved_Excluding_IEs
     (F1, F2 : Byte_Array; MHR : Valid_MAC_Header) is
   begin
      Lemma_Frame_Control_Preserved (F1, F2, MHR);
      Lemma_Addressing_Fields_Preserved (F1, F2, MHR);
      Lemma_Aux_Security_Header_Preserved (F1, F2, MHR);
   end Lemma_MHR_Preserved_Excluding_IEs;

end AdaBee.MAC.Frames.Headers.Encoder_Model.Lemmas;
