--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

with AdaBee.MAC.Frames.Headers.Decoder_Model.Lemmas;

package body AdaBee.MAC.Frames.Layouts
  with SPARK_Mode
is

   ------------------
   -- Formal_Model --
   ------------------

   package body Formal_Model
     with SPARK_Mode
   is

      ---------------------------------------
      -- Lemma_MAC_Header_Layout_Preserved --
      ---------------------------------------

      procedure Lemma_MAC_Header_Layout_Preserved
        (F1, F2 : Byte_Array; Layout : Frame_Layout)
      is
         pragma Unreferenced (Layout);
      begin
         Headers.Decoder_Model.Lemmas.Lemma_MHR_Valid_Preserved (F1, F2);
         Headers.Decoder_Model.Lemmas.Lemma_Header_IEs_Preserved (F1, F2);
         Headers.Decoder_Model.Lemmas.Lemma_MHR_Offsets_Preserved (F1, F2);
      end Lemma_MAC_Header_Layout_Preserved;

      ----------------------------------------
      -- Lemma_MAC_Payload_Layout_Preserved --
      ----------------------------------------

      procedure Lemma_MAC_Payload_Layout_Preserved
        (F1, F2 : Byte_Array; Layout : Frame_Layout)
      is
         pragma Unreferenced (Layout);
      begin
         Headers.Decoder_Model.Lemmas.Lemma_MHR_Valid_Preserved (F1, F2);
         Headers.Decoder_Model.Lemmas.Lemma_Header_IEs_Preserved (F1, F2);
         Headers.Decoder_Model.Lemmas.Lemma_MHR_Offsets_Preserved (F1, F2);
         Headers.Decoder_Model.Lemmas.Lemma_MHR_Lengths_Preserved (F1, F2);
      end Lemma_MAC_Payload_Layout_Preserved;

   end Formal_Model;

end AdaBee.MAC.Frames.Layouts;
